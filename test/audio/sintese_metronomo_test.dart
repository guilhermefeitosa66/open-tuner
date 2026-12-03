import 'package:flutter_test/flutter_test.dart';
import 'package:open_tuner/audio/sintese.dart';
import 'package:open_tuner/dominio/metronomo.dart';

void main() {
  test('um tempo dura 60/BPM segundos, em amostras inteiras', () {
    expect(amostrasPorTempo(60), taxaSintese);
    expect(amostrasPorTempo(120), taxaSintese ~/ 2);
    expect(amostrasPorTempo(96), (taxaSintese * 60 / 96).round());
  });

  test('o clique forte é mais alto que o normal e some rápido', () {
    double pico(Acento a) =>
        cliqueMetronomo(a).fold(0.0, (m, v) => v.abs() > m ? v.abs() : m);
    expect(pico(Acento.forte), greaterThan(pico(Acento.normal)));
    final clique = cliqueMetronomo(Acento.forte);
    expect(clique.length / taxaSintese, lessThan(0.1));
  });

  for (final compasso in compassos) {
    for (final bpm in [bpmMinimo, 96, bpmMaximo]) {
      test('trecho em $compasso a $bpm BPM: compassos inteiros e cliques '
          'no começo de cada tempo', () {
        final trecho = trechoMetronomo(bpm: bpm, compasso: compasso);
        final porTempo = amostrasPorTempo(bpm);
        final a = trecho.amostras;
        expect(a.length, trecho.compassos * compasso.tempos * porTempo);
        expect(a.length / taxaSintese, greaterThanOrEqualTo(8));
        // O som de cada tempo começa no começo dele, e o fim do tempo
        // (antes do próximo clique) é silêncio.
        for (var t = 0; t < compasso.tempos; t++) {
          final inicio = t * porTempo;
          var energia = 0.0;
          for (var i = inicio; i < inicio + 200; i++) {
            energia += a[i].abs();
          }
          expect(energia, greaterThan(1), reason: 'tempo ${t + 1}');
          expect(a[inicio + porTempo - 1].abs(), lessThan(1e-3));
        }
      });
    }
  }
}
