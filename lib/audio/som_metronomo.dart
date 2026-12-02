import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'registro.dart';

/// Quem toca o trecho do metrônomo em laço.
abstract class SomMetronomo {
  /// Começa a tocar o [wav] em laço, do começo, cortando o que tocava antes.
  /// Termina quando o som começou (ou falhou: o metrônomo segue no visual).
  Future<void> tocar(Uint8List wav);

  Future<void> parar();

  /// Onde o laço está agora, ou null se não se sabe. Serve para acertar o
  /// relógio da pauta com o som que sai de fato.
  Future<Duration?> posicao();

  void descartar();
}

/// O [SomMetronomo] do aparelho, pelo plugin `audioplayers`.
///
/// O trecho já traz os cliques nas amostras certas; o plugin só repete o
/// arquivo. Assim o ritmo não depende de um temporizador do Dart, que atrasa
/// quando a tela tem muito o que desenhar.
class SomMetronomoAparelho implements SomMetronomo {
  AudioPlayer? _jogador;

  AudioPlayer get _pronto => _jogador ??= AudioPlayer()
    ..setReleaseMode(ReleaseMode.loop)
    ..setAudioContext(_contexto);

  /// O metrônomo toca junto com a música de outro app (quem estuda com um
  /// acompanhamento), sem abaixar o volume dela.
  static final _contexto = AudioContext(
    android: AudioContextConfig(
      focus: AudioContextConfigFocus.mixWithOthers,
    ).buildAndroid(),
    iOS: AudioContextConfig(
      focus: AudioContextConfigFocus.mixWithOthers,
    ).buildIOS(),
  );

  @override
  Future<void> tocar(Uint8List wav) async {
    final jogador = _pronto;
    try {
      await jogador.stop();
      await jogador.play(BytesSource(wav, mimeType: 'audio/wav'));
    } catch (erro) {
      registrar('não foi possível tocar o metrônomo: $erro');
    }
  }

  @override
  Future<void> parar() async {
    try {
      await _jogador?.stop();
    } catch (erro) {
      registrar('não foi possível parar o metrônomo: $erro');
    }
  }

  @override
  Future<Duration?> posicao() async {
    try {
      return await _jogador?.getCurrentPosition();
    } catch (_) {
      return null;
    }
  }

  @override
  void descartar() {
    unawaited(_jogador?.dispose());
    _jogador = null;
  }
}
