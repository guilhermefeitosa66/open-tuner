import 'package:flutter_test/flutter_test.dart';
import 'package:open_tuner/audio/sintese.dart';
import 'package:open_tuner/dados/ajustes.dart';
import 'package:open_tuner/dados/preferencias.dart';
import 'package:open_tuner/dominio/metronomo.dart';
import 'package:open_tuner/features/metronomo/controlador_metronomo.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../apoio/abrir_app.dart';

/// O metrônomo com som e relógio falsos.
class Bancada {
  Bancada._(this.preferencias, this.disco);

  static Future<Bancada> abrir([
    Map<String, Object> guardado = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(guardado);
    final disco = await SharedPreferences.getInstance();
    return Bancada._(await Preferencias.carregar(), disco);
  }

  final Preferencias preferencias;
  final SharedPreferences disco;
  final som = SomMetronomoFalso();
  final telaLigada = <bool>[];
  Duration agora = Duration.zero;
  late final ajustes = Ajustes(preferencias);
  late final ControladorMetronomo controlador = ControladorMetronomo(
    preferencias: preferencias,
    ajustes: ajustes,
    som: som,
    relogio: () => agora,
    definirTelaLigada: (ligada) async => telaLigada.add(ligada),
  );

  /// Um tempo no andamento atual.
  Duration get umTempo => Duration(
    microseconds: (amostrasPorTempo(controlador.bpm) / taxaSintese * 1e6)
        .round(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('abre parado, em 96 BPM e 4/4, com som', () async {
    final b = await Bancada.abrir();
    final c = b.controlador;
    expect(c.tocando, isFalse);
    expect(c.tempoAgora(), isNull);
    expect(c.bpm, bpmPadrao);
    expect(c.compasso.rotulo, '4/4');
    expect(c.comSom, isTrue);
    expect(c.andamento, Andamento.andante);
  });

  test('tocar começa o laço e o relógio conta os tempos', () async {
    final b = await Bancada.abrir();
    final c = b.controlador..tocar();
    await Future<void>.delayed(Duration.zero);
    expect(b.som.trechos, hasLength(1));
    expect(c.tempoAgora(), 0);
    b.agora += b.umTempo * 5 + b.umTempo ~/ 2;
    expect(c.tempoAgora(), closeTo(5.5, 1e-4));
    c.parar();
    expect(b.som.tocando, isFalse);
    expect(c.tempoAgora(), isNull);
  });

  test(
    'a contagem segue sem voltar ao começo quando o laço dá a volta',
    () async {
      final b = await Bancada.abrir();
      final c = b.controlador..tocar();
      await Future<void>.delayed(Duration.zero);
      // PCM de 16 bits: dois bytes por amostra, um tempo inteiro por clique.
      final tempos = b.som.trechos.single.length ~/ 2 / amostrasPorTempo(c.bpm);
      expect(tempos, 16);
      var antes = c.tempoAgora()!;
      for (var i = 0; i < 40; i++) {
        b.agora += b.umTempo;
        final agora = c.tempoAgora()!;
        expect(agora - antes, closeTo(1, 1e-4), reason: 'tempo ${i + 1}');
        antes = agora;
      }
      expect(b.som.trechos, hasLength(1), reason: 'o som não recomeça');
      c.dispose();
    },
  );

  testWidgets('mudar o andamento tocando recomeça no compasso seguinte, '
      'depois da espera', (tester) async {
    final b = await Bancada.abrir();
    final c = b.controlador..tocar();
    await tester.pump();
    b.agora += b.umTempo * 6; // no 3º tempo do 2º compasso
    c
      ..definirBpm(100)
      ..definirBpm(110)
      ..definirBpm(120);
    await tester.pump(const Duration(milliseconds: 100));
    expect(b.som.trechos, hasLength(1), reason: 'ainda arrastando');
    await tester.pump(ControladorMetronomo.esperaAplicar);
    expect(b.som.trechos, hasLength(2));
    // Recomeça no primeiro tempo do 3º compasso.
    expect(c.tempoAgora(), 8);
    c.dispose();
  });

  test(
    'trocar o compasso tocando recomeça na hora, sem perder a conta',
    () async {
      final b = await Bancada.abrir();
      final c = b.controlador..tocar();
      b.agora += b.umTempo * 5;
      c.definirCompasso(compassos.indexWhere((x) => x.rotulo == '3/4'));
      expect(c.compassoTocando.rotulo, '3/4');
      // Estava no 2º compasso de 4/4: o 3/4 começa no 3º compasso.
      expect(c.tempoAgora(), 6);
      c.dispose();
    },
  );

  test('sem som, a pauta continua e o som não toca', () async {
    final b = await Bancada.abrir();
    final c = b.controlador..tocar();
    await Future<void>.delayed(Duration.zero);
    c.alternarSom();
    expect(b.som.tocando, isFalse);
    expect(c.tocando, isTrue);
    b.agora += b.umTempo * 2;
    expect(c.tempoAgora(), closeTo(2, 1e-4));
    expect(b.disco.getBool('metronomoSom'), isFalse);
    c.alternarSom();
    await Future<void>.delayed(Duration.zero);
    expect(b.som.tocando, isTrue);
    c.dispose();
  });

  test('TAP marca o andamento', () async {
    final b = await Bancada.abrir();
    final c = b.controlador;
    for (var i = 0; i < 4; i++) {
      c.tocarNoRitmo();
      b.agora += const Duration(milliseconds: 750);
    }
    expect(c.bpm, 80);
    expect(b.disco.getInt('metronomoBpm'), 80);
  });

  test('guarda e restaura andamento, compasso e som', () async {
    final b = await Bancada.abrir({
      'metronomoBpm': 132,
      'metronomoCompasso': '6/8',
      'metronomoSom': false,
    });
    final c = b.controlador;
    expect(c.bpm, 132);
    expect(c.compasso.rotulo, '6/8');
    expect(c.comSom, isFalse);
    c.definirCompasso(compassos.indexWhere((x) => x.rotulo == '7/8'));
    expect(b.disco.getString('metronomoCompasso'), '7/8');
  });

  test('o andamento fica entre o mínimo e o máximo', () async {
    final b = await Bancada.abrir();
    final c = b.controlador..definirBpm(5);
    expect(c.bpm, bpmMinimo);
    c.mudarBpm(-1);
    expect(c.bpm, bpmMinimo);
    c.definirBpm(400);
    expect(c.bpm, bpmMaximo);
  });

  test('esconder para de tocar; mostrar mantém a tela ligada', () async {
    final b = await Bancada.abrir();
    final c = b.controlador..mostrar();
    expect(b.telaLigada.last, isTrue);
    c.tocar();
    c.esconder();
    expect(c.tocando, isFalse);
    expect(b.som.tocando, isFalse);
  });

  testWidgets('o relógio segue a posição do laço que o aparelho informa', (
    tester,
  ) async {
    final b = await Bancada.abrir();
    final c = b.controlador..tocar();
    await tester.pump();
    // O som saiu 100 ms adiantado em relação ao relógio.
    b.agora += const Duration(seconds: 2);
    b.som.posicaoInformada = const Duration(milliseconds: 2100);
    await tester.pump(const Duration(seconds: 2));
    final antes = c.tempoAgora()!;
    final esperado = 2 / (amostrasPorTempo(c.bpm) / taxaSintese);
    // Corrige metade da diferença por vez.
    expect(antes - esperado, closeTo(0.05 / (60 / c.bpm), 0.01));
    c.dispose();
  });
}
