import 'package:flutter_test/flutter_test.dart';
import 'package:open_tuner/dominio/metronomo.dart';

Compasso compassoDe(String rotulo) =>
    compassos.firstWhere((c) => c.rotulo == rotulo);

void main() {
  group('compassos', () {
    test('vão de 2/4 a 12/8, e o padrão é 4/4', () {
      expect(compassos.map((c) => c.rotulo), [
        '2/4',
        '3/4',
        '4/4',
        '5/4',
        '6/8',
        '7/8',
        '9/8',
        '12/8',
      ]);
      expect(compassos[compassoPadrao].rotulo, '4/4');
    });

    test('os grupos somam os tempos de cada compasso', () {
      for (final c in compassos) {
        expect(c.grupos.reduce((a, b) => a + b), c.tempos, reason: c.rotulo);
      }
    });

    test('o primeiro tempo é forte; o começo de cada grupo, médio', () {
      const f = Acento.forte, m = Acento.medio, n = Acento.normal;
      expect(compassoDe('4/4').acentos, [f, n, n, n]);
      expect(compassoDe('3/4').acentos, [f, n, n]);
      expect(compassoDe('5/4').acentos, [f, n, n, m, n]);
      expect(compassoDe('6/8').acentos, [f, n, n, m, n, n]);
      expect(compassoDe('7/8').acentos, [f, n, m, n, m, n, n]);
      expect(compassoDe('12/8').acentos.where((a) => a == m), hasLength(3));
    });
  });

  group('andamentos', () {
    test('cada BPM cai na faixa do nome certo', () {
      expect(Andamento.de(30), Andamento.grave);
      expect(Andamento.de(40), Andamento.largo);
      expect(Andamento.de(96), Andamento.andante);
      expect(Andamento.de(108), Andamento.moderato);
      expect(Andamento.de(120), Andamento.allegro);
      expect(Andamento.de(199), Andamento.presto);
      expect(Andamento.de(250), Andamento.prestissimo);
    });

    test('o BPM de cada atalho fica na própria faixa', () {
      for (final a in Andamento.values) {
        expect(Andamento.de(a.bpm), a, reason: a.name);
        expect(a.bpm, inInclusiveRange(bpmMinimo, bpmMaximo));
      }
    });

    test('o BPM fica entre o mínimo e o máximo', () {
      expect(limitarBpm(10), bpmMinimo);
      expect(limitarBpm(999), bpmMaximo);
      expect(limitarBpm(96.4), 96);
    });
  });

  group('TAP', () {
    Duration ms(int v) => Duration(milliseconds: v);

    test('um toque só não dá andamento', () {
      expect(MarcadorToque().tocar(ms(0)), isNull);
    });

    test('toques a cada meio segundo dão 120 BPM', () {
      final marcador = MarcadorToque();
      int? bpm;
      for (var i = 0; i < 4; i++) {
        bpm = marcador.tocar(ms(500 * i));
      }
      expect(bpm, 120);
    });

    test('a média usa só os últimos toques', () {
      final marcador = MarcadorToque(maximoDeToques: 3);
      var t = 0;
      for (final intervalo in [1000, 1000, 500, 500]) {
        t += intervalo;
        marcador.tocar(ms(t));
      }
      expect(marcador.tocar(ms(t + 500)), 120);
    });

    test('uma pausa longa começa uma contagem nova', () {
      final marcador = MarcadorToque();
      marcador
        ..tocar(ms(0))
        ..tocar(ms(400));
      expect(marcador.tocar(ms(5000)), isNull);
      expect(marcador.tocar(ms(5600)), 100);
    });
  });
}
