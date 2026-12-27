import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../audio/sintese.dart';
import '../../audio/som_metronomo.dart';
import '../../dados/ajustes.dart';
import '../../dados/preferencias.dart';
import '../../dominio/metronomo.dart';
import '../afinador/controlador_afinador.dart';

/// O relógio do metrônomo: o tempo desde um ponto fixo qualquer.
typedef Relogio = Duration Function();

/// O metrônomo por trás da tela: andamento, compasso, som e o relógio que diz
/// à pauta em que tempo estamos.
///
/// O som é um trecho de compassos inteiros, sintetizado de uma vez e tocado
/// em laço sem emenda ([trechoMetronomo]); a pauta conta o tempo pelo relógio, que é
/// acertado de tempos em tempos pela posição do laço que o aparelho informa.
/// Mudar o andamento, o compasso ou religar o som recomeça no primeiro tempo
/// do compasso seguinte.
class ControladorMetronomo extends ChangeNotifier {
  ControladorMetronomo({
    required Preferencias preferencias,
    required this.ajustes,
    SomMetronomo? som,
    Relogio? relogio,
    DefinirTelaLigada? definirTelaLigada,
  }) : _preferencias = preferencias,
       _som = som ?? SomMetronomoAparelho(),
       _relogio = relogio ?? _relogioPadrao(),
       _definirTelaLigada = definirTelaLigada ?? telaLigadaPeloPlugin,
       _bpm = preferencias.bpm,
       _indiceCompasso = preferencias.compasso,
       _comSom = preferencias.somMetronomo {
    ajustes.addListener(_aplicarTelaLigada);
  }

  static Relogio _relogioPadrao() {
    final cronometro = Stopwatch()..start();
    return () => cronometro.elapsed;
  }

  final Preferencias _preferencias;
  final Ajustes ajustes;
  final SomMetronomo _som;
  final Relogio _relogio;
  final DefinirTelaLigada _definirTelaLigada;
  late final MarcadorToque _toques = MarcadorToque();

  int _bpm;
  int _indiceCompasso;
  bool _comSom;
  bool _tocando = false;
  bool _visivel = false;
  bool _descartado = false;

  /// O BPM com que o som e o relógio estão contando agora. Fica para trás do
  /// [bpm] enquanto o andamento está sendo arrastado ([_esperaAplicar]).
  int _bpmTocando = 0;
  Compasso _compassoTocando = compassos[compassoPadrao];

  /// Quando começou o trecho atual, no [_relogio].
  Duration _inicio = Duration.zero;

  /// Compassos inteiros contados antes do trecho atual.
  int _compassosAntes = 0;

  Timer? _esperaAplicar;
  Timer? _acerto;

  /// O último trecho sintetizado, para não refazer o mesmo.
  ({int bpm, Compasso compasso, Uint8List pcm, Duration duracao})? _trecho;

  int get bpm => _bpm;
  int get indiceCompasso => _indiceCompasso;
  Compasso get compasso => compassos[_indiceCompasso];
  Andamento get andamento => Andamento.de(_bpm);
  bool get comSom => _comSom;
  bool get tocando => _tocando;

  /// Espera entre a última mudança de andamento e o recomeço do som: arrastar
  /// o andamento não recomeça o compasso a cada BPM.
  static const esperaAplicar = Duration(milliseconds: 300);

  // ----------------------------------------------------------- o tempo ---

  /// Duração de um tempo no andamento que está tocando, na mesma conta de
  /// amostras do trecho (para o relógio e o som não se afastarem).
  double get _segundosPorTempo => amostrasPorTempo(_bpmTocando) / taxaSintese;

  /// Em que tempo estamos, contando do primeiro tempo do primeiro compasso
  /// (0,0) e com a fração já andada do tempo atual; null parado.
  double? tempoAgora() {
    if (!_tocando) return null;
    final decorrido = (_relogio() - _inicio).inMicroseconds / 1e6;
    final tempos = decorrido < 0 ? 0.0 : decorrido / _segundosPorTempo;
    return _compassosAntes * _compassoTocando.tempos + tempos;
  }

  /// O compasso que [tempoAgora] devolve; enquanto o novo não entra (a
  /// espera de [esperaAplicar]), ainda o antigo.
  Compasso get compassoTocando => _tocando ? _compassoTocando : compasso;

  // ----------------------------------------------------------- comandos ---

  void alternar() => _tocando ? parar() : tocar();

  void tocar() {
    if (_tocando || _descartado) return;
    _tocando = true;
    _compassosAntes = 0;
    _comecarTrecho();
    _acerto?.cancel();
    _acerto = Timer.periodic(const Duration(seconds: 2), (_) => _acertar());
    notifyListeners();
  }

  void parar() {
    if (!_tocando) return;
    _tocando = false;
    _esperaAplicar?.cancel();
    _acerto?.cancel();
    unawaited(_som.parar());
    notifyListeners();
  }

  void definirBpm(int valor) {
    final novo = limitarBpm(valor);
    if (novo == _bpm) return;
    _bpm = novo;
    _preferencias.bpm = novo;
    _agendarRecomeco();
    notifyListeners();
  }

  void mudarBpm(int passo) => definirBpm(_bpm + passo);

  void definirCompasso(int indice) {
    final novo = indice.clamp(0, compassos.length - 1);
    if (novo == _indiceCompasso) return;
    _indiceCompasso = novo;
    _preferencias.compasso = novo;
    if (_tocando) {
      // O compasso muda na hora: a pauta precisa redesenhar as barras.
      _esperaAplicar?.cancel();
      _recomecar();
    }
    notifyListeners();
  }

  void alternarSom() {
    _comSom = !_comSom;
    _preferencias.somMetronomo = _comSom;
    if (_tocando) {
      if (_comSom) {
        _recomecar();
      } else {
        unawaited(_som.parar());
      }
    }
    notifyListeners();
  }

  /// Um toque no botão TAP.
  void tocarNoRitmo() {
    final bpm = _toques.tocar(_relogio());
    if (bpm != null) definirBpm(bpm);
  }

  // ----------------------------------------------------- ciclo de vida ---

  /// A tela do metrônomo apareceu.
  void mostrar() {
    _visivel = true;
    _aplicarTelaLigada();
  }

  /// A tela do metrônomo saiu (troca para o afinador, app em segundo plano):
  /// para de tocar. Nada toca escondido.
  void esconder() {
    _visivel = false;
    parar();
    _toques.esquecer();
    _aplicarTelaLigada();
  }

  void _aplicarTelaLigada() {
    if (_descartado || !_visivel) return;
    unawaited(_definirTelaLigada(ajustes.telaLigada));
  }

  // ------------------------------------------------------------ interno ---

  void _agendarRecomeco() {
    if (!_tocando) return;
    _esperaAplicar?.cancel();
    _esperaAplicar = Timer(esperaAplicar, _recomecar);
  }

  /// Recomeça no primeiro tempo do compasso seguinte ao que estava tocando.
  void _recomecar() {
    if (!_tocando || _descartado) return;
    final agora = tempoAgora() ?? 0;
    _compassosAntes = (agora / _compassoTocando.tempos).floor() + 1;
    _comecarTrecho();
  }

  void _comecarTrecho() {
    _bpmTocando = _bpm;
    _compassoTocando = compasso;
    _inicio = _relogio();
    if (!_comSom) return;
    final trecho = _trechoPara(_bpm, compasso);
    unawaited(() async {
      await _som.tocar(trecho.pcm);
      // O som saiu agora: o relógio conta daqui, se nada mudou no caminho.
      if (_tocando && identical(_trecho, trecho)) _inicio = _relogio();
    }());
  }

  ({int bpm, Compasso compasso, Uint8List pcm, Duration duracao}) _trechoPara(
    int bpm,
    Compasso compasso,
  ) {
    final atual = _trecho;
    if (atual != null && atual.bpm == bpm && atual.compasso == compasso) {
      return atual;
    }
    final gerado = trechoMetronomo(bpm: bpm, compasso: compasso);
    return _trecho = (
      bpm: bpm,
      compasso: compasso,
      pcm: pcm16(gerado.amostras),
      duracao: Duration(
        microseconds: (duracaoDe(gerado.amostras) * 1e6).round(),
      ),
    );
  }

  /// Acerta o relógio pela posição do laço que o aparelho informa: o som
  /// demora um pouco a sair, e o relógio do Dart e o do áudio se afastam.
  Future<void> _acertar() async {
    final trecho = _trecho;
    if (!_tocando || !_comSom || trecho == null) return;
    final posicao = await _som.posicao();
    if (posicao == null || !_tocando || !identical(_trecho, trecho)) return;
    final laco = trecho.duracao.inMicroseconds;
    if (laco <= 0) return;
    final esperado = (_relogio() - _inicio).inMicroseconds % laco;
    var diferenca = posicao.inMicroseconds - esperado;
    if (diferenca > laco / 2) diferenca -= laco;
    if (diferenca < -laco / 2) diferenca += laco;
    // Só corrige diferença plausível, e pela metade, sem saltos na pauta.
    if (diferenca.abs() < 8000 || diferenca.abs() > 300000) return;
    _inicio -= Duration(microseconds: diferenca ~/ 2);
  }

  @override
  void dispose() {
    _descartado = true;
    ajustes.removeListener(_aplicarTelaLigada);
    _esperaAplicar?.cancel();
    _acerto?.cancel();
    unawaited(_som.parar());
    _som.descartar();
    super.dispose();
  }
}
