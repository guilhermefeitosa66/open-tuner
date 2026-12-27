import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../audio/fonte_audio.dart';
import '../../audio/janela_deslizante.dart';
import '../../audio/registro.dart';
import '../../audio/tocador.dart';
import '../../dados/ajustes.dart';
import '../../dados/preferencias.dart';
import '../../dominio/afinacoes.dart';
import '../../dominio/detector.dart';
import '../../dominio/dobra_harmonicos.dart';
import '../../dominio/escolha_corda.dart';
import '../../dominio/estado_corda.dart';
import '../../dominio/filtro_kalman.dart';
import '../../dominio/marcador_afinada.dart';
import '../../dominio/nota.dart';
import '../../dominio/sensibilidade.dart';
import 'historico_leituras.dart';

/// O que o indicador mostra agora.
@immutable
class LeituraTela {
  const LeituraTela({
    required this.corda,
    required this.cents,
    required this.frequencia,
    required this.estado,
    this.numero = 0,
    this.progresso = 0,
  });

  /// Nenhuma corda soando: indicador vazio no centro.
  static const ociosa = LeituraTela(
    corda: null,
    cents: 0,
    frequencia: 0,
    estado: null,
  );

  /// Índice da corda alvo na afinação.
  final int? corda;

  /// Onde fica o ponteiro: o desvio até a corda alvo, em cents, já sem o
  /// tremor da leitura.
  final double cents;

  /// O número escrito no indicador, em cents inteiros. Tem histerese: fica
  /// parado com a corda parada, e anda em escada com a tarraxa.
  final int numero;

  /// Frequência medida, em Hz.
  final double frequencia;

  /// null quando ociosa.
  final EstadoCorda? estado;

  /// Quanto falta para a corda ganhar a marca, de 0 a 1: enche o indicador.
  final double progresso;

  bool get ehOciosa => estado == null;

  @override
  bool operator ==(Object outro) =>
      outro is LeituraTela &&
      outro.corda == corda &&
      outro.cents == cents &&
      outro.frequencia == frequencia &&
      outro.estado == estado &&
      outro.numero == numero &&
      outro.progresso == progresso;

  @override
  int get hashCode =>
      Object.hash(corda, cents, frequencia, estado, numero, progresso);
}

/// Liga e desliga o "manter a tela ligada".
typedef DefinirTelaLigada = Future<void> Function(bool ligada);

/// O "manter a tela ligada" do aparelho, pelo `wakelock_plus`.
Future<void> telaLigadaPeloPlugin(bool ligada) async {
  try {
    await WakelockPlus.toggle(enable: ligada);
  } catch (erro) {
    registrar('wakelock falhou: $erro');
  }
}

Future<void> _vibrarCurto() => HapticFeedback.vibrate();

/// O afinador por trás da tela: escuta a [FonteAudio], detecta a frequência,
/// leva de volta à fundamental as leituras num harmônico ([DobraHarmonicos]),
/// escolhe a corda, filtra o que a tela mostra ([FiltroKalman]: ponteiro,
/// número e marca de afinada) e marca as cordas afinadas.
///
/// Quatro canais de aviso, para a tela redesenhar só o que mudou:
/// - o próprio controlador: instrumento, afinação, Auto, corda alvo, cordas
///   afinadas e permissão (muda pouco);
/// - [leitura]: o indicador, a cada análise;
/// - [historico]: o rastro, a cada análise;
/// - [nivel]: o som que chega ao microfone, a cada análise.
class ControladorAfinador extends ChangeNotifier {
  ControladorAfinador({
    required this.fonte,
    required Preferencias preferencias,
    required this.ajustes,
    DefinirTelaLigada? definirTelaLigada,
    Future<void> Function()? vibrar,
    Tocador? tocador,
  }) : _preferencias = preferencias,
       _definirTelaLigada = definirTelaLigada ?? telaLigadaPeloPlugin,
       _vibrar = vibrar ?? _vibrarCurto,
       _tocador = tocador ?? TocadorAparelho() {
    _instrumento = instrumentoPorId(preferencias.instrumento ?? '');
    _afinacao = _instrumento.afinacao(preferencias.afinacao ?? '');
    _escolha = EscolhaCorda(alvos: _alvos(), pares: _instrumento.pares);
    _dobra = DobraHarmonicos(alvos: _alvos(), pares: _instrumento.pares);
    _montarDetector();
    _aplicarLimiar();
    _a4 = ajustes.a4;
    _precisao = ajustes.precisao;
    ajustes.addListener(_aoMudarAjustes);
  }

  final FonteAudio fonte;
  final Ajustes ajustes;
  final Preferencias _preferencias;
  final DefinirTelaLigada _definirTelaLigada;
  final Future<void> Function() _vibrar;
  final Tocador _tocador;

  /// Análises por segundo (o salto da janela sai daqui).
  static const analisesPorSegundo = 25;

  /// Depois de um som do próprio app, quanto tempo a mais o afinador fica
  /// surdo, pelo eco e pelo atraso do alto-falante.
  static const folgaDoSom = 0.25;

  /// Sem nenhuma corda soando por este tempo, as marcas somem (RF-09).
  static const tempoParaLimparMarcas = 120.0;

  /// Silêncio depois do qual o indicador volta ao centro, vazio.
  static const tempoParaOcioso = 1.5;

  /// Palhetada nova, para recomeçar o anel e o aviso: a energia da janela
  /// passa este fator sobre a média das últimas [analisesDeEnergia]
  /// análises. Mais exigente que a palhetada do filtro, que existe para
  /// descartar o ataque: o batimento de uma nota que continua soando
  /// (±40% de energia) não pode fazer o aviso repetir sozinho.
  static const fatorPalhetadaNova = 2.0;
  static const analisesDeEnergia = 10;

  /// Depois de a corda se confirmar afinada, por quanto tempo uma palhetada
  /// nova ainda não recomeça o anel e o aviso.
  static const intervaloEntreAvisos = 1.0;

  /// Com a tela ociosa, duas leituras concordam se ficam a menos disto, em
  /// cents.
  static const concordancia = 50.0;

  /// Por quanto tempo, em segundos, a leitura que espera a confirmação vale
  /// (o detector pode rejeitar uma análise entre as duas).
  static const validadePendente = 0.25;

  final HistoricoLeituras historico = HistoricoLeituras();
  final ValueNotifier<LeituraTela> leitura = ValueNotifier(LeituraTela.ociosa);

  /// O nível do microfone na última análise (RMS), para o medidor dos
  /// ajustes: é o mesmo valor que o detector compara com o limiar.
  final ValueNotifier<double> nivel = ValueNotifier(0);

  late Instrumento _instrumento;
  late Afinacao _afinacao;

  /// O app abre sempre em Auto (RF-04); só tocar numa corda ou desligar a
  /// chave sai dele, e isso não fica guardado.
  bool _auto = true;
  late EscolhaCorda _escolha;
  late DobraHarmonicos _dobra;
  late DetectorFrequencia _detector;
  late JanelaDeslizante _janela;
  late int _a4;
  late Precisao _precisao;
  late final FiltroKalman _filtro = FiltroKalman(precisao: ajustes.precisao);
  final MarcadorAfinada _marcador = MarcadorAfinada();
  final Set<int> _afinadas = {};

  /// A corda já se confirmou afinada nesta nota: o anel está cheio e o aviso
  /// já tocou. Volta a false (e o anel a zero) a cada palhetada nova, quando
  /// o ✓ apaga, na troca de corda e no silêncio: toda vez que a corda chega
  /// à nota de novo, o anel enche e o aviso toca, mesmo numa corda já
  /// marcada (uma corda afinada desafina com a tensão das seguintes, e quem
  /// afina confere de novo).
  bool _confirmada = false;
  double _tempoConfirmacao = double.negativeInfinity;

  /// Energia das últimas análises e o instante da última palhetada nova (ver
  /// [fatorPalhetadaNova]). Uma palhetada logo depois do aviso fica guardada
  /// e recomeça o anel quando o [intervaloEntreAvisos] passar.
  final List<double> _energias = [];
  double _ultimaPalhetadaNova = double.negativeInfinity;

  /// Depois do Recomeçar, a marca só volta a contar com uma nota nova: uma
  /// palhetada depois da limpeza, outra corda ou o silêncio.
  bool _esperandoNotaNova = false;
  double _tempoLimpeza = double.negativeInfinity;
  EstadoPermissao _permissao = EstadoPermissao.desconhecida;

  bool _visivel = false;
  bool _descartado = false;
  bool _iniciando = false;
  StreamSubscription<List<double>>? _assinatura;

  /// Relógio do áudio, em segundos de som analisado. Mede o tempo afinado e
  /// os 2 min sem som sem depender do relógio de parede.
  double _tempo = 0;
  double _ultimoSom = 0;

  /// Até este instante do relógio do áudio o microfone está ouvindo o som do
  /// próprio app (a corda de referência, o aviso): as leituras são ignoradas,
  /// senão a corda de referência marcaria a si mesma como afinada.
  double _surdoAte = -1;
  int? _cordaDaLeitura;

  /// Com a tela ociosa, a leitura só aparece quando a seguinte concorda com
  /// ela: a primeira análise depois do silêncio sai às vezes na oitava de
  /// baixo ou num harmônico, e mostrada levava o ponteiro à borda (e o Auto,
  /// à corda errada). Esta é a leitura que espera a confirmação, em Hz, e o
  /// instante dela.
  double? _pendente;
  double _tempoPendente = double.negativeInfinity;

  // Medição do detector em modo debug.
  final Stopwatch _cronometro = Stopwatch();
  int _analisesMedidas = 0;

  Instrumento get instrumento => _instrumento;
  Afinacao get afinacao => _afinacao;
  bool get auto => _auto;
  EstadoPermissao get permissao => _permissao;
  bool get escutando => _assinatura != null;

  /// Cordas marcadas como afinadas, por índice.
  Set<int> get afinadas => Set.unmodifiable(_afinadas);

  /// A corda alvo: a fixada no modo manual, ou a que o Auto escolheu.
  int? get cordaAlvo => _escolha.atual;

  /// Frequência da corda [indice] com a referência atual.
  double frequenciaAlvo(int indice) =>
      _afinacao.notas[indice].frequencia(_a4.toDouble());

  List<double> _alvos() => [
    for (final nota in _afinacao.notas) nota.frequencia(ajustes.a4.toDouble()),
  ];

  void _montarDetector() {
    _detector = DetectorFrequencia(
      taxaAmostragem: fonte.taxaAmostragem,
      frequenciaMinima: _instrumento.frequenciaMinima * 0.8,
      frequenciaMaxima: _instrumento.frequenciaMaxima * 1.3,
    );
    _janela = JanelaDeslizante(
      tamanho: _detector.tamanhoEntradaRecomendada,
      salto: (fonte.taxaAmostragem / analisesPorSegundo).round(),
    );
  }

  // ------------------------------------------------------------ escolhas ---

  void escolherInstrumento(Instrumento instrumento) {
    if (instrumento.id == _instrumento.id) return;
    _instrumento = instrumento;
    _preferencias.instrumento = instrumento.id;
    // Outro instrumento, outras cordas: a corda fixada não vale mais nada.
    _auto = true;
    _montarDetector();
    _trocarAfinacao(instrumento.padrao);
  }

  void escolherAfinacao(Afinacao afinacao) {
    if (afinacao.id == _afinacao.id) return;
    _trocarAfinacao(afinacao);
  }

  void _trocarAfinacao(Afinacao afinacao) {
    _afinacao = afinacao;
    _preferencias.afinacao = afinacao.id;
    _afinadas.clear();
    _escolha = EscolhaCorda(alvos: _alvos(), pares: _instrumento.pares);
    _dobra = DobraHarmonicos(alvos: _alvos(), pares: _instrumento.pares);
    _aplicarLimiar();
    if (!_auto) _escolha.fixar(0);
    _recomecarLeitura();
    notifyListeners();
  }

  /// Limpa as marcas de corda afinada (o botão Recomeçar): para afinar outro
  /// instrumento igual, ou conferir tudo de novo. O instrumento, a afinação
  /// e a corda alvo continuam.
  void limparMarcas() {
    if (_afinadas.isEmpty) return;
    _afinadas.clear();
    _rearmar();
    // A corda que acabou de ser afinada costuma estar ainda soando: sem
    // esperar, ela ganharia a marca de novo em 0,6 s, e o instrumento
    // seguinte começaria com uma corda "afinada" que ninguém afinou.
    _esperandoNotaNova = true;
    _tempoLimpeza = _tempo;
    notifyListeners();
  }

  /// Liga ou desliga o Auto. Desligar fixa a corda atual (ou a primeira).
  void definirAuto(bool ligado) {
    if (ligado == _auto) return;
    _auto = ligado;
    if (ligado) {
      _escolha.liberar();
    } else {
      _escolha.fixar(_escolha.atual ?? 0);
    }
    notifyListeners();
  }

  /// Tocar no botão de uma corda: fixa a corda, desliga o Auto e toca o som
  /// dela, na afinação e na referência atuais (RF-05).
  void tocarCorda(int indice) {
    _auto = false;
    _escolha.fixar(indice);
    final duracao = _tocador.tocarCorda(frequenciaAlvo(indice));
    _ensurdecer(duracao);
    // O filtro não ouve o período surdo: a energia de antes não diz nada
    // sobre a palhetada que vem depois do som.
    _filtro
      ..reiniciar()
      ..esquecerEnergia();
    _rearmar();
    _esperandoNotaNova = false;
    _dobra.reiniciar();
    _cordaDaLeitura = null;
    _pendente = null;
    leitura.value = LeituraTela.ociosa;
    notifyListeners();
  }

  /// Recomeça a contagem para a corda se confirmar afinada: o anel volta a
  /// zero, e o aviso toca de novo na próxima vez que ela chegar à nota.
  void _rearmar() {
    _marcador.reiniciar();
    _confirmada = false;
  }

  void _ensurdecer(Duration duracao) {
    // Sem escutar, o microfone não ouve o som; e o relógio do áudio parado
    // deixaria o afinador surdo quando a escuta começasse.
    if (!escutando) return;
    _surdoAte = math.max(
      _surdoAte,
      _tempo + duracao.inMicroseconds / 1e6 + folgaDoSom,
    );
  }

  void _aoMudarAjustes() {
    _aplicarLimiar();
    final precisao = ajustes.precisao;
    _filtro.precisao = precisao;
    if (precisao != _precisao) {
      // Uma corda marcada com ±5 cents pode estar fora de ±2: as marcas de
      // uma tolerância maior não valem na menor (na volta, valem).
      if (precisao.tolerancia < _precisao.tolerancia) {
        _rearmar();
        if (_afinadas.isNotEmpty) {
          _afinadas.clear();
          notifyListeners();
        }
      }
      _precisao = precisao;
    }
    if (ajustes.a4 != _a4) {
      _a4 = ajustes.a4;
      final fixada = _auto ? null : _escolha.atual;
      _escolha.trocarAlvos(_alvos());
      _dobra.trocarAlvos(_alvos());
      if (fixada != null) _escolha.fixar(fixada);
      // Com outra referência, as cordas marcadas ficaram desafinadas.
      _afinadas.clear();
      _recomecarLeitura();
      notifyListeners();
    }
    _aplicarTelaLigada();
  }

  /// Leva a sensibilidade escolhida ao detector e a quem reconhece a
  /// palhetada pela energia.
  void _aplicarLimiar() {
    _detector.energiaMinima = rmsDeDb(ajustes.limiarDb);
    final palhetada = energiaPalhetadaPara(ajustes.limiarDb);
    _filtro.energiaPalhetada = palhetada;
    _dobra.energiaPalhetada = palhetada;
  }

  void _recomecarLeitura() {
    _filtro.esquecerTudo();
    _janela.limpar();
    _rearmar();
    _esperandoNotaNova = false;
    _dobra.reiniciar();
    _escolha.soltar();
    _cordaDaLeitura = null;
    _pendente = null;
    historico.limpar();
    leitura.value = LeituraTela.ociosa;
  }

  // ----------------------------------------------------------- permissão ---

  Future<void> pedirPermissao() async {
    _definirPermissao(await fonte.pedirPermissao());
    await _iniciarSePuder();
  }

  Future<void> abrirConfiguracoes() => fonte.abrirConfiguracoes();

  void _definirPermissao(EstadoPermissao estado) {
    if (_descartado || estado == _permissao) return;
    _permissao = estado;
    notifyListeners();
  }

  // --------------------------------------------------------- ciclo de vida ---

  /// A tela ficou visível (abriu, ou o app voltou para a frente): confere a
  /// permissão, que pode ter mudado nas configurações, e volta a escutar.
  Future<void> retomar() async {
    _visivel = true;
    _aplicarTelaLigada();
    _definirPermissao(await fonte.estadoPermissao());
    await _iniciarSePuder();
  }

  /// O app foi para segundo plano ou a tela apagou: solta o microfone.
  Future<void> pausar() async {
    _visivel = false;
    _aplicarTelaLigada();
    await _pararEscuta();
  }

  void _aplicarTelaLigada() {
    if (_descartado) return;
    unawaited(_definirTelaLigada(_visivel && ajustes.telaLigada));
  }

  Future<void> _iniciarSePuder() async {
    if (_descartado ||
        !_visivel ||
        _permissao != EstadoPermissao.concedida ||
        _assinatura != null ||
        _iniciando) {
      return;
    }
    _iniciando = true;
    try {
      final amostras = await fonte.iniciar();
      if (_descartado || !_visivel) {
        await fonte.parar();
        return;
      }
      _assinatura = amostras.listen(
        _aoReceber,
        onError: (Object erro) => registrar('erro na captura: $erro'),
      );
      notifyListeners();
    } catch (erro) {
      registrar('não foi possível escutar: $erro');
    } finally {
      _iniciando = false;
    }
  }

  Future<void> _pararEscuta() async {
    final assinatura = _assinatura;
    _assinatura = null;
    // O período surdo está no relógio do áudio, que para junto com a
    // escuta: o som do app já terá acabado quando ela voltar.
    _surdoAte = -1;
    // Depois do cancel nenhum bloco chega mais; não precisa esperar.
    unawaited(assinatura?.cancel());
    await fonte.parar();
    if (_descartado) return;
    nivel.value = 0;
    _recomecarLeitura();
    notifyListeners();
  }

  // ------------------------------------------------------------- análise ---

  void _aoReceber(List<double> amostras) {
    if (_descartado) return;
    _janela.adicionar(amostras, _analisar);
  }

  void _analisar(Float64List janela) {
    _tempo += _janela.salto / fonte.taxaAmostragem;
    if (_tempo < _surdoAte) {
      historico.adicionar(null);
      return;
    }

    Leitura? medida;
    if (kDebugMode) {
      _cronometro.start();
      medida = _detector.analisar(janela);
      _cronometro.stop();
      if (++_analisesMedidas == 100) {
        final media = _cronometro.elapsedMicroseconds / _analisesMedidas / 1000;
        registrar(
          'detector: ${media.toStringAsFixed(2)} ms por análise '
          '(${janela.length} amostras), pico ${_pico(janela)}, '
          'última leitura ${medida?.frequencia.toStringAsFixed(1)} Hz',
        );
        _cronometro.reset();
        _analisesMedidas = 0;
      }
    } else {
      medida = _detector.analisar(janela);
    }

    nivel.value = _detector.energia;

    // Leituras num harmônico (ou sub-harmônico) da nota que está soando
    // voltam à fundamental; a dobra precisa de todas as análises, com a
    // energia, para seguir a nota e reconhecer a palhetada.
    final rms = _rms(janela);
    _acompanharEnergia(rms);
    final corrigida = _dobra.corrigir(medida, rms: rms);
    if (corrigida == null) {
      // O filtro também precisa das análises sem leitura: é a energia delas
      // que marca a palhetada seguinte.
      _filtro.adicionar(tempo: _tempo, cents: null, rms: rms);
      _aoSilenciar();
    } else {
      _aoOuvir(corrigida.frequencia, rms);
    }
  }

  void _acompanharEnergia(double rms) {
    var media = 0.0;
    for (final e in _energias) {
      media += e;
    }
    if (_energias.isNotEmpty) media /= _energias.length;
    if (rms >= _filtro.energiaPalhetada && rms > fatorPalhetadaNova * media) {
      _ultimaPalhetadaNova = _tempo;
    }
    _energias.add(rms);
    if (_energias.length > analisesDeEnergia) _energias.removeAt(0);
  }

  /// Energia das amostras que o detector analisa (as últimas da janela).
  double _rms(Float64List janela) {
    final n = math.min(_detector.tamanhoJanela, janela.length);
    var soma = 0.0;
    for (var i = janela.length - n; i < janela.length; i++) {
      soma += janela[i] * janela[i];
    }
    return n == 0 ? 0 : math.sqrt(soma / n);
  }

  static String _pico(List<double> amostras) {
    var pico = 0.0;
    for (final a in amostras) {
      if (a.abs() > pico) pico = a.abs();
    }
    return pico.toStringAsFixed(3);
  }

  void _aoSilenciar() {
    historico.adicionar(null);
    _marcador.adicionar(
      tempo: _tempo,
      duracao: _janela.salto / fonte.taxaAmostragem,
      afinada: false,
    );
    if (!leitura.value.ehOciosa && _tempo - _ultimoSom >= tempoParaOcioso) {
      leitura.value = LeituraTela.ociosa;
      _filtro.reiniciar();
      // No Auto, a corda seguinte se escolhe direto, como na abertura: medida
      // contra a de antes, levaria o ponteiro à borda até a troca.
      _escolha.soltar();
      _pendente = null;
      _rearmar();
      _esperandoNotaNova = false;
    }
    if (_afinadas.isNotEmpty && _tempo - _ultimoSom >= tempoParaLimparMarcas) {
      _afinadas.clear();
      notifyListeners();
    }
  }

  void _aoOuvir(double frequencia, double rms) {
    _ultimoSom = _tempo;
    final ociosa = leitura.value.ehOciosa;
    var confirmada = true;
    if (ociosa) {
      final pendente = _tempo - _tempoPendente <= validadePendente
          ? _pendente
          : null;
      confirmada =
          pendente != null &&
          centsEntre(frequencia, pendente).abs() <= concordancia;
      if (!confirmada && pendente != null) {
        // A leitura que esperava não se confirmou (a oitava de baixo, um
        // harmônico): o filtro e a escolha da corda recomeçam por esta.
        _filtro.reiniciar();
        _escolha.soltar();
      }
      _pendente = frequencia;
      _tempoPendente = _tempo;
    }
    final anterior = _escolha.atual;
    final corda = _escolha.escolher(frequencia);
    final cordaNova = corda != _cordaDaLeitura;
    if (cordaNova) {
      _cordaDaLeitura = corda;
      _rearmar();
    }
    final exibicao = _filtro.adicionar(
      tempo: _tempo,
      cents: _escolha.cents(frequencia, corda),
      rms: rms,
      cordaNova: cordaNova,
    )!;
    if (!confirmada) {
      // O filtro já seguiu a leitura; a tela espera a seguinte confirmar.
      historico.adicionar(null);
      return;
    }
    final cents = exibicao.ponteiro;
    // A marca de afinada vem do filtro, com histerese: não pisca na borda da
    // tolerância. Fora dela, a cor segue a distância do ponteiro.
    final estado = exibicao.afinada
        ? EstadoCorda.afinada
        : (cents.abs() <= limitePerto ? EstadoCorda.perto : EstadoCorda.longe);

    // Corda tocada de novo, ou que saiu da nota depois de confirmada: o anel
    // recomeça, para encher e avisar outra vez quando ela chegar à nota.
    if (_confirmada &&
        (estado != EstadoCorda.afinada ||
            (_ultimaPalhetadaNova > _tempoConfirmacao &&
                _tempo - _tempoConfirmacao >= intervaloEntreAvisos))) {
      _rearmar();
    }
    // O rastro segue o indicador: com o ✓, o círculo está na linha do
    // centro, e o ponto do rastro também.
    historico.adicionar(
      estado == EstadoCorda.afinada ? 0 : cents,
      estado: estado,
    );

    // A frequência mostrada sai do ponteiro, para andar junto com ele. Num
    // par da viola, a oitava de cima mede contra o dobro.
    var alvo = frequenciaAlvo(corda);
    if (_instrumento.pares &&
        centsEntre(frequencia, alvo * 2).abs() <
            centsEntre(frequencia, alvo).abs()) {
      alvo *= 2;
    }
    var avisar = corda != anterior || ociosa;
    // Para a marca da corda, só conta o tempo dentro da tolerância (RF-09):
    // o ✓ fica aceso até 1,6 × ela, e a corda parada logo fora não pode
    // ganhar a marca por ter passado pela nota.
    if (_esperandoNotaNova &&
        (cordaNova || _ultimaPalhetadaNova > _tempoLimpeza)) {
      _esperandoNotaNova = false;
    }
    final afinada = _marcador.adicionar(
      tempo: _tempo,
      duracao: _janela.salto / fonte.taxaAmostragem,
      afinada:
          !_esperandoNotaNova &&
          estado == EstadoCorda.afinada &&
          cents.abs() <= ajustes.precisao.tolerancia,
    );
    if (afinada && !_confirmada) {
      _confirmada = true;
      _tempoConfirmacao = _tempo;
      _afinadas.add(corda);
      unawaited(_vibrar());
      _ensurdecer(_tocador.tocarAfinada());
      avisar = true;
    }
    leitura.value = LeituraTela(
      corda: corda,
      cents: cents,
      frequencia: alvo * math.pow(2, cents / 1200),
      estado: estado,
      numero: exibicao.numero,
      // Confirmada nesta nota: o anel fica cheio enquanto durar o ✓ (sem o
      // ✓ ela já foi rearmada, e o anel recomeça do tempo somado).
      progresso: _confirmada ? 1 : _marcador.progresso,
    );
    if (avisar) notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    ajustes.removeListener(_aoMudarAjustes);
    unawaited(_assinatura?.cancel());
    _assinatura = null;
    unawaited(fonte.parar());
    unawaited(_definirTelaLigada(false));
    _tocador.descartar();
    historico.dispose();
    leitura.dispose();
    nivel.dispose();
    super.dispose();
  }
}
