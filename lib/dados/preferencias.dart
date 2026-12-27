import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../dominio/estado_corda.dart';
import '../dominio/metronomo.dart';
import '../dominio/sensibilidade.dart';

/// Tema escolhido nos ajustes.
enum TemaEscolhido { sistema, claro, escuro }

/// A ferramenta aberta na tela: o afinador ou o metrônomo.
enum Ferramenta { afinador, metronomo }

/// Como os nomes das notas aparecem: letras (C D E) ou solfejo (Dó Ré Mi).
enum Notacao { letras, solfejo }

/// Faixa da referência do Lá (A4), em Hz.
const a4Minimo = 430;
const a4Maximo = 450;
const a4Padrao = 440;

/// O que o usuário escolheu, guardado no aparelho (RF-18).
///
/// Lê tudo de uma vez ao abrir; cada escrita vai para o disco sem esperar,
/// porque a tela não depende de a gravação terminar.
class Preferencias {
  Preferencias._(this._disco);

  static Future<Preferencias> carregar() async =>
      Preferencias._(await SharedPreferences.getInstance());

  final SharedPreferences _disco;

  static const _chaveInstrumento = 'instrumento';
  static const _chaveAfinacao = 'afinacao';
  static const _chaveTema = 'tema';
  static const _chaveNotacao = 'notacao';
  static const _chaveTolerancia = 'tolerancia';
  static const _chaveLimiar = 'limiarMicrofone';

  /// Até a 1.2 a tolerância era uma de duas opções, 'normal' ou 'fina'.
  static const _chavePrecisaoAntiga = 'precisao';
  static const _chaveA4 = 'a4';
  static const _chaveTelaLigada = 'telaLigada';
  static const _chaveIdioma = 'idioma';
  static const _chaveFerramenta = 'ferramenta';
  static const _chaveBpm = 'metronomoBpm';
  static const _chaveCompasso = 'metronomoCompasso';
  static const _chaveSomMetronomo = 'metronomoSom';

  /// Id do instrumento, ou null na primeira abertura.
  String? get instrumento => _disco.getString(_chaveInstrumento);
  set instrumento(String? id) => _gravarTexto(_chaveInstrumento, id);

  /// Id da afinação do instrumento guardado.
  String? get afinacao => _disco.getString(_chaveAfinacao);
  set afinacao(String? id) => _gravarTexto(_chaveAfinacao, id);

  TemaEscolhido get tema =>
      _lerEnum(TemaEscolhido.values, _chaveTema, TemaEscolhido.sistema);
  set tema(TemaEscolhido valor) => _gravarTexto(_chaveTema, valor.name);

  Notacao get notacao =>
      _lerEnum(Notacao.values, _chaveNotacao, Notacao.letras);
  set notacao(Notacao valor) => _gravarTexto(_chaveNotacao, valor.name);

  /// A tolerância escolhida; quem tinha a precisão fina de antes continua
  /// com ela.
  Precisao get precisao {
    final cents = _disco.getInt(_chaveTolerancia);
    if (cents != null) return Precisao(cents).limitada;
    return _disco.getString(_chavePrecisaoAntiga) == 'fina'
        ? Precisao.fina
        : Precisao.normal;
  }

  set precisao(Precisao valor) =>
      unawaited(_disco.setInt(_chaveTolerancia, valor.cents));

  /// O limiar do microfone, em dB (ver [limiarPadraoDb]).
  int get limiarDb =>
      limitarLimiar(_disco.getInt(_chaveLimiar) ?? limiarPadraoDb);
  set limiarDb(int valor) => unawaited(_disco.setInt(_chaveLimiar, valor));

  int get a4 =>
      (_disco.getInt(_chaveA4) ?? a4Padrao).clamp(a4Minimo, a4Maximo).toInt();
  set a4(int valor) => unawaited(_disco.setInt(_chaveA4, valor));

  bool get telaLigada => _disco.getBool(_chaveTelaLigada) ?? true;
  set telaLigada(bool valor) =>
      unawaited(_disco.setBool(_chaveTelaLigada, valor));

  /// Código do idioma escolhido nos ajustes ('pt', 'en', 'es'); null segue o
  /// idioma do aparelho.
  String? get idioma => _disco.getString(_chaveIdioma);
  set idioma(String? codigo) => _gravarTexto(_chaveIdioma, codigo);

  /// A ferramenta que estava aberta da última vez.
  Ferramenta get ferramenta =>
      _lerEnum(Ferramenta.values, _chaveFerramenta, Ferramenta.afinador);
  set ferramenta(Ferramenta valor) =>
      _gravarTexto(_chaveFerramenta, valor.name);

  /// Andamento do metrônomo, em BPM.
  int get bpm => limitarBpm(_disco.getInt(_chaveBpm) ?? bpmPadrao);
  set bpm(int valor) => unawaited(_disco.setInt(_chaveBpm, valor));

  /// Índice do compasso do metrônomo em [compassos], pelo rótulo ("6/8").
  int get compasso {
    final rotulo = _disco.getString(_chaveCompasso);
    final i = compassos.indexWhere((c) => c.rotulo == rotulo);
    return i < 0 ? compassoPadrao : i;
  }

  set compasso(int indice) =>
      _gravarTexto(_chaveCompasso, compassos[indice].rotulo);

  /// O metrônomo com som (true) ou só no visual.
  bool get somMetronomo => _disco.getBool(_chaveSomMetronomo) ?? true;
  set somMetronomo(bool valor) =>
      unawaited(_disco.setBool(_chaveSomMetronomo, valor));

  T _lerEnum<T extends Enum>(List<T> valores, String chave, T padrao) {
    final nome = _disco.getString(chave);
    for (final valor in valores) {
      if (valor.name == nome) return valor;
    }
    return padrao;
  }

  void _gravarTexto(String chave, String? valor) {
    unawaited(
      valor == null ? _disco.remove(chave) : _disco.setString(chave, valor),
    );
  }
}
