import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_tuner/dominio/metronomo.dart';

import '../apoio/abrir_app.dart';

/// Abre o metrônomo pelo seletor do alto.
Future<void> abrirMetronomo(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('ferramenta-metronomo')));
  await tester.pump();
}

/// Para o metrônomo antes do fim do teste (o desenho da pauta pede quadros
/// enquanto ele toca).
Future<void> pararSeTocando(WidgetTester tester) async {
  final tocar = find.byKey(const Key('tocar-metronomo'));
  if (find.byTooltip('Parar').evaluate().isNotEmpty) {
    await tester.tap(tocar);
    await tester.pump();
  }
}

void main() {
  testWidgets('o seletor troca para o metrônomo e o microfone fecha', (
    tester,
  ) async {
    final app = await abrirApp(tester);
    expect(app.fonte.escutando, isTrue);
    expect(find.text('Metrônomo'), findsOneWidget);

    await abrirMetronomo(tester);
    expect(app.fonte.escutando, isFalse);
    expect(find.byKey(const Key('auto')), findsNothing);
    expect(find.byKey(const Key('botao-instrumento')), findsNothing);
    expect(find.byKey(const Key('tambor-bpm')), findsOneWidget);
    expect(find.text('Andante'), findsWidgets);
    expect(find.text('4/4'), findsWidgets);
    expect(app.preferencias.getString('ferramenta'), 'metronomo');
    expect(app.telaLigada.last, isTrue);

    // De volta ao afinador, o microfone abre de novo.
    await tester.tap(find.byKey(const Key('ferramenta-afinador')));
    await tester.pump();
    await tester.pump();
    expect(app.fonte.escutando, isTrue);
    expect(find.byKey(const Key('auto')), findsOneWidget);
  });

  testWidgets(
    'abre no metrônomo se foi o último usado, sem abrir o microfone',
    (tester) async {
      final app = await abrirApp(
        tester,
        preferencias: {'ferramenta': 'metronomo', 'metronomoBpm': 132},
      );
      expect(app.fonte.escutando, isFalse);
      expect(find.text('132'), findsOneWidget);
      expect(find.text('Allegro'), findsWidgets);
    },
  );

  testWidgets('tocar e parar; trocar de ferramenta para o som', (tester) async {
    final app = await abrirApp(tester);
    await abrirMetronomo(tester);

    await tester.tap(find.byKey(const Key('tocar-metronomo')));
    await tester.pump();
    expect(app.somMetronomo.tocando, isTrue);
    expect(find.byTooltip('Parar'), findsOneWidget);
    app.agora += const Duration(seconds: 1);
    await tester.pump(const Duration(milliseconds: 16));

    await tester.tap(find.byKey(const Key('ferramenta-afinador')));
    await tester.pump();
    expect(app.somMetronomo.tocando, isFalse);
  });

  testWidgets('− e + e os atalhos mudam o andamento', (tester) async {
    final app = await abrirApp(tester);
    await abrirMetronomo(tester);

    await tester.tap(find.byKey(const Key('bpm-mais')));
    await tester.pump();
    expect(find.text('${bpmPadrao + 1}'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bpm-menos')));
    await tester.tap(find.byKey(const Key('bpm-menos')));
    await tester.pump();
    expect(app.preferencias.getInt('metronomoBpm'), bpmPadrao - 1);

    await tester.ensureVisible(find.byKey(const Key('andamento-adagio')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('andamento-adagio')));
    await tester.pump();
    expect(app.preferencias.getInt('metronomoBpm'), Andamento.adagio.bpm);

    // O fim da fila rola para os lados, sem barra de rolagem.
    expect(find.byType(Scrollbar), findsNothing);
    await tester.drag(
      find.byKey(const Key('atalhos-andamento')),
      const Offset(-900, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('andamento-prestissimo')));
    await tester.pump();
    expect(app.preferencias.getInt('metronomoBpm'), Andamento.prestissimo.bpm);
  });

  testWidgets('a fila de andamentos abre mostrando o andamento atual', (
    tester,
  ) async {
    await abrirApp(
      tester,
      preferencias: {'ferramenta': 'metronomo', 'metronomoBpm': 190},
    );
    await tester.pump();
    final fila = tester.getRect(find.byKey(const Key('atalhos-andamento')));
    final presto = tester.getRect(find.byKey(const Key('andamento-presto')));
    expect(presto.left, greaterThanOrEqualTo(fila.left));
    expect(presto.right, lessThanOrEqualTo(fila.right));
  });

  testWidgets('arrastar o tambor para cima acelera, para baixo desacelera', (
    tester,
  ) async {
    final app = await abrirApp(tester);
    await abrirMetronomo(tester);
    final tambor = find.byKey(const Key('tambor-bpm'));

    await tester.drag(tambor, const Offset(0, -140));
    await tester.pump();
    final subiu = app.preferencias.getInt('metronomoBpm')!;
    expect(subiu, greaterThan(bpmPadrao + 5));

    await tester.drag(tambor, const Offset(0, 280));
    await tester.pump();
    expect(app.preferencias.getInt('metronomoBpm')!, lessThan(subiu - 10));
  });

  testWidgets('tocar no controle do compasso escolhe a parada mais perto', (
    tester,
  ) async {
    final app = await abrirApp(tester);
    await abrirMetronomo(tester);
    final seletor = find.byKey(const Key('seletor-compasso'));
    final caixa = tester.getRect(seletor);

    // A última parada (12/8) fica na ponta direita da trilha.
    await tester.tapAt(Offset(caixa.right - 12, caixa.top + 24));
    await tester.pump();
    expect(app.preferencias.getString('metronomoCompasso'), '12/8');

    await tester.tapAt(Offset(caixa.left + 12, caixa.top + 24));
    await tester.pump();
    expect(app.preferencias.getString('metronomoCompasso'), '2/4');
  });

  testWidgets('o TAP marca o andamento pelos toques', (tester) async {
    final app = await abrirApp(tester);
    await abrirMetronomo(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('tap')));
      app.agora += const Duration(milliseconds: 500);
    }
    await tester.pump();
    expect(app.preferencias.getInt('metronomoBpm'), 120);
  });

  testWidgets('desligar o som deixa só o visual', (tester) async {
    final app = await abrirApp(tester);
    await abrirMetronomo(tester);
    await tester.tap(find.byKey(const Key('som-metronomo')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('tocar-metronomo')));
    await tester.pump();
    expect(app.somMetronomo.trechos, isEmpty);
    expect(find.byTooltip('Parar'), findsOneWidget);
    await pararSeTocando(tester);
  });

  testWidgets('em segundo plano o metrônomo para', (tester) async {
    final app = await abrirApp(tester);
    await abrirMetronomo(tester);
    await tester.tap(find.byKey(const Key('tocar-metronomo')));
    await tester.pump();
    for (final estado in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(estado);
    }
    await tester.pump();
    expect(app.somMetronomo.tocando, isFalse);
    expect(app.fonte.escutando, isFalse);
  });

  for (final tela in const [Size(360, 640), Size(390, 844), Size(430, 932)]) {
    for (final idioma in const [
      Locale('pt', 'BR'),
      Locale('en'),
      Locale('es'),
    ]) {
      testWidgets('cabe em ${tela.width.toInt()} × ${tela.height.toInt()} '
          '(${idioma.languageCode}) com texto a 130%', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await abrirApp(tester, tela: tela, idioma: idioma);
        await abrirMetronomo(tester);
        await tester.tap(find.byKey(const Key('tocar-metronomo')));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
        // Os botões de baixo dá para alcançar (rolando, se a tela é baixa).
        await tester.ensureVisible(find.byKey(const Key('som-metronomo')));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('tocar-metronomo')));
        await tester.pump();
      });
    }
  }
}
