import 'dart:async';

import 'package:flutter/services.dart';

import 'registro.dart';
import 'sintese.dart';

/// Quem toca o trecho do metrônomo em laço.
abstract class SomMetronomo {
  /// Começa a tocar o [pcm] (16 bits, mono, em [taxaSintese]) em laço, do
  /// começo, cortando o que tocava antes. O laço não pode ter emenda: um
  /// atraso na volta faz quem toca junto perder o compasso.
  /// Termina quando o som começou (ou falhou: o metrônomo segue no visual).
  Future<void> tocar(Uint8List pcm);

  Future<void> parar();

  /// Onde o laço está agora, ou null se não se sabe. Serve para acertar o
  /// relógio da pauta com o som que sai de fato.
  Future<Duration?> posicao();

  void descartar();
}

/// O [SomMetronomo] do aparelho, pelo canal de plataforma `opentuner/laco`
/// (`LacoDeAudio.kt` no Android, `LacoDeAudio.swift` no iOS).
///
/// O trecho já traz os cliques nas amostras certas, e o lado nativo o repete
/// como um fluxo contínuo: depois da última amostra vem a primeira. O
/// `audioplayers` não serve aqui, porque o MediaPlayer do Android faz uma
/// pausa de mais de 100 ms a cada volta ao começo do arquivo.
class SomMetronomoAparelho implements SomMetronomo {
  static const _canal = MethodChannel('opentuner/laco');

  @override
  Future<void> tocar(Uint8List pcm) async {
    try {
      await _canal.invokeMethod<void>('tocar', {
        'pcm': pcm,
        'taxa': taxaSintese,
      });
    } catch (erro) {
      registrar('não foi possível tocar o metrônomo: $erro');
    }
  }

  @override
  Future<void> parar() async {
    try {
      await _canal.invokeMethod<void>('parar');
    } catch (erro) {
      registrar('não foi possível parar o metrônomo: $erro');
    }
  }

  @override
  Future<Duration?> posicao() async {
    try {
      final micros = await _canal.invokeMethod<int>('posicao');
      return micros == null ? null : Duration(microseconds: micros);
    } catch (_) {
      return null;
    }
  }

  @override
  void descartar() => unawaited(parar());
}
