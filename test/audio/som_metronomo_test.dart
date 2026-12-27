import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_tuner/audio/sintese.dart';
import 'package:open_tuner/audio/som_metronomo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const canal = MethodChannel('opentuner/laco');
  final mensageiro =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => mensageiro.setMockMethodCallHandler(canal, null));

  test('manda o PCM e a taxa, e lê a posição em microssegundos', () async {
    final chamadas = <MethodCall>[];
    mensageiro.setMockMethodCallHandler(canal, (chamada) async {
      chamadas.add(chamada);
      return chamada.method == 'posicao' ? 1500000 : null;
    });
    final som = SomMetronomoAparelho();
    final pcm = pcm16(Float64List.fromList([0, 1, -1, 2]));
    await som.tocar(pcm);
    expect(chamadas.single.method, 'tocar');
    expect(chamadas.single.arguments, {'pcm': pcm, 'taxa': taxaSintese});
    expect(pcm.buffer.asInt16List(), [0, 32767, -32767, 32767]);
    expect(await som.posicao(), const Duration(milliseconds: 1500));
    await som.parar();
    expect(chamadas.last.method, 'parar');
  });

  test('falha do aparelho não derruba o metrônomo', () async {
    mensageiro.setMockMethodCallHandler(
      canal,
      (_) async => throw PlatformException(code: 'laco'),
    );
    final som = SomMetronomoAparelho();
    await som.tocar(Uint8List(2));
    expect(await som.posicao(), isNull);
    await som.parar();
  });
}
