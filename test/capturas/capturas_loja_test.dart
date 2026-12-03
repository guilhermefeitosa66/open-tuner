// Gera as capturas de tela das fichas das lojas em docs/loja/capturas/, com o
// app de verdade ouvindo um seno sintético (sem microfone e sem som).
//
// Fica fora da suíte normal: só roda com CAPTURAS=1 e --update-goldens.
//
//   CAPTURAS=1 flutter test test/capturas --update-goldens
//
// Saem dois formatos, a 3×: 1080 × 1920 (360 × 640 lógicos), a proporção 9:16
// que a Play Store aceita, em docs/loja/capturas/<idioma>/; e 1290 × 2796
// (430 × 932), o iPhone de 6,9" que a App Store exige, em
// docs/loja/capturas/ios/<idioma>/. A App Store recusa PNG com canal alfa:
// antes de enviar, `python3 tool/capturas_sem_alfa.py`.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio/abrir_app.dart';
import '../apoio/fonte_audio_falsa.dart';
import '../apoio/fontes.dart';

/// Pasta dentro de docs/loja/capturas/ e tamanho lógico da tela.
const _formatos = [('', Size(360, 640)), ('ios/', Size(430, 932))];

/// No aparelho, os ícones vêm da fonte do Material e os símbolos que o app
/// não empacota (♭, ♯, as bandeiras) vêm das fontes do sistema. O teste não
/// tem nenhuma das duas: carrega a do SDK do Flutter e as Noto do Linux, que
/// são as mesmas do Android.
Future<void> _carregarIconesESimbolos(WidgetTester tester) async {
  final flutter = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final fontes = {
    'MaterialIcons':
        '${flutter.path}/artifacts/material_fonts/MaterialIcons-Regular.otf',
    'NotoSansSymbols':
        '/usr/share/fonts/truetype/noto/NotoSansSymbols-Regular.ttf',
    'NotoSansSymbols2':
        '/usr/share/fonts/truetype/noto/NotoSansSymbols2-Regular.ttf',
    'NotoColorEmoji': '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf',
  };
  await tester.runAsync(() async {
    for (final MapEntry(key: familia, value: caminho) in fontes.entries) {
      final arquivo = File(caminho);
      if (!arquivo.existsSync()) {
        throw StateError('Fonte não encontrada: $caminho');
      }
      final bytes = await arquivo.readAsBytes();
      await (FontLoader(
        familia,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });
}

/// Leva a corda de [de] a [ate] cents em torno de [alvo], em passos de
/// 120 ms, para o rastro mostrar o caminho até a nota.
Future<void> _afinar(
  WidgetTester tester,
  FonteAudioFalsa fonte,
  double alvo, {
  required double de,
  required double ate,
  int passos = 14,
}) async {
  for (var i = 0; i <= passos; i++) {
    final cents = de + (ate - de) * i / passos;
    fonte.frequencia = FonteAudioFalsa.desviada(alvo, cents);
    await esperar(tester, const Duration(milliseconds: 120));
  }
}

const _fallback = ['NotoSansSymbols', 'NotoSansSymbols2', 'NotoColorEmoji'];

/// Só os textos com ♭, ♯ ou emoji, e sem widgets embutidos (o logotipo e as
/// oitavas usam WidgetSpan, que não sobrevive à troca do texto).
bool _precisaDeFallback(InlineSpan span) {
  var temWidget = false;
  span.visitChildren((filho) {
    if (filho is PlaceholderSpan) temWidget = true;
    return !temWidget;
  });
  if (temWidget) return false;
  return span.toPlainText().runes.any(
    (r) => r == 0x266D || r == 0x266F || r >= 0x1F000,
  );
}

InlineSpan _comFallback(InlineSpan span) {
  if (span is! TextSpan) return span;
  return TextSpan(
    text: span.text,
    style: (span.style ?? const TextStyle()).copyWith(
      fontFamilyFallback: _fallback,
    ),
    children: span.children?.map(_comFallback).toList(),
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

/// O teste não tem fallback de fonte: o que a Manrope e a Fraunces não têm
/// (♭, ♯, as bandeiras) sai como um quadrado. Antes da captura, cada texto já
/// desenhado ganha as Noto como fallback, o que o Android faz sozinho.
Future<void> _capturar(
  WidgetTester tester,
  String pasta,
  String idioma,
  String nome,
) async {
  void visitar(RenderObject objeto) {
    if (objeto is RenderParagraph && _precisaDeFallback(objeto.text)) {
      objeto.text = _comFallback(objeto.text);
    }
    objeto.visitChildren(visitar);
  }

  visitar(tester.renderObject(find.byType(MaterialApp)));
  // Sem avançar o relógio: nenhum bloco de áudio chega e nada se reconstrói.
  await tester.pump();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('../../docs/loja/capturas/$pasta$idioma/$nome.png'),
  );
}

void main() {
  final ligado = Platform.environment['CAPTURAS'] == '1';

  for (final (pasta, tela) in _formatos) {
    for (final (idioma, locale) in const [
      ('en', Locale('en', 'US')),
      ('pt', Locale('pt', 'BR')),
      ('es', Locale('es', '419')),
    ]) {
      group('$pasta$idioma', () {
        testWidgets('1 ukulele, corda frouxa', skip: !ligado, (tester) async {
          await carregarFontesDoApp(tester);
          await _carregarIconesESimbolos(tester);
          final fonte = FonteAudioFalsa();
          await abrirApp(
            tester,
            idioma: locale,
            tela: tela,
            fonte: fonte,
            preferencias: const {'instrumento': 'ukulele', 'tema': 'claro'},
          );
          // E4, a terceira corda: vem de longe e para um pouco abaixo.
          await _afinar(tester, fonte, 329.6275569128699, de: -38, ate: -12);
          await esperar(tester, const Duration(milliseconds: 600));
          await _capturar(tester, pasta, idioma, '1-frouxa');
          fonte.frequencia = null;
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('2 violão, corda afinada', skip: !ligado, (tester) async {
          await carregarFontesDoApp(tester);
          await _carregarIconesESimbolos(tester);
          final fonte = FonteAudioFalsa();
          await abrirApp(
            tester,
            idioma: locale,
            tela: tela,
            fonte: fonte,
            preferencias: const {'instrumento': 'violao', 'tema': 'claro'},
          );
          // G3: chega de cima e fica na nota até o anel fechar.
          await _afinar(tester, fonte, 195.99771799087463, de: 30, ate: 0);
          await esperar(tester, const Duration(milliseconds: 1800));
          await _capturar(tester, pasta, idioma, '2-afinada');
          fonte.frequencia = null;
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('3 tema escuro, corda apertada', skip: !ligado, (
          tester,
        ) async {
          await carregarFontesDoApp(tester);
          await _carregarIconesESimbolos(tester);
          final fonte = FonteAudioFalsa();
          await abrirApp(
            tester,
            idioma: locale,
            tela: tela,
            fonte: fonte,
            preferencias: const {'instrumento': 'violao', 'tema': 'escuro'},
          );
          // B3: passa da nota e fica acima.
          await _afinar(tester, fonte, 246.94165062806206, de: -20, ate: 24);
          await esperar(tester, const Duration(milliseconds: 600));
          await _capturar(tester, pasta, idioma, '3-apertada');
          fonte.frequencia = null;
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('4 instrumentos', skip: !ligado, (tester) async {
          await carregarFontesDoApp(tester);
          await _carregarIconesESimbolos(tester);
          await abrirApp(
            tester,
            idioma: locale,
            tela: tela,
            preferencias: const {'instrumento': 'violao', 'tema': 'claro'},
          );
          await tester.tap(find.byKey(const Key('botao-instrumento')));
          await esperar(tester, const Duration(milliseconds: 800));
          await _capturar(tester, pasta, idioma, '4-instrumentos');
          await tester.pumpWidget(const SizedBox());
        });

        testWidgets('5 ajustes', skip: !ligado, (tester) async {
          await carregarFontesDoApp(tester);
          await _carregarIconesESimbolos(tester);
          await abrirApp(
            tester,
            idioma: locale,
            tela: tela,
            preferencias: const {'instrumento': 'ukulele', 'tema': 'escuro'},
          );
          await tester.tap(find.byKey(const Key('abrir-ajustes')));
          await esperar(tester, const Duration(milliseconds: 800));
          await _capturar(tester, pasta, idioma, '5-ajustes');
          await tester.pumpWidget(const SizedBox());
        });
      });
    }
  }
}
