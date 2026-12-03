import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/tema.dart';
import '../../dominio/metronomo.dart';
import 'controlador_metronomo.dart';

/// A pauta do metrônomo: uma partitura de percussão que corre da direita para
/// a esquerda sob um cursor fixo. Cada tempo tem uma coluna suave que mostra
/// quanto ele dura; a do tempo que soa fica mais marcada, e a do compasso
/// atual, levemente tingida. As barras de compasso chegam e passam.
class PautaMetronomo extends StatefulWidget {
  const PautaMetronomo({super.key, required this.controlador});

  final ControladorMetronomo controlador;

  /// Altura do desenho.
  static const altura = 132.0;

  @override
  State<PautaMetronomo> createState() => _PautaMetronomoState();
}

class _PautaMetronomoState extends State<PautaMetronomo>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _atualizar());
  final ValueNotifier<double?> _tempo = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    widget.controlador.addListener(_aoMudar);
    _aoMudar();
  }

  @override
  void didUpdateWidget(PautaMetronomo antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.controlador != widget.controlador) {
      antigo.controlador.removeListener(_aoMudar);
      widget.controlador.addListener(_aoMudar);
      _aoMudar();
    }
  }

  void _aoMudar() {
    final tocando = widget.controlador.tocando;
    if (tocando && !_ticker.isActive) unawaited(_ticker.start());
    if (!tocando && _ticker.isActive) _ticker.stop();
    _atualizar();
    // O compasso pode ter mudado: o pintor novo leva o atual.
    if (mounted) setState(() {});
  }

  void _atualizar() => _tempo.value = widget.controlador.tempoAgora();

  @override
  void dispose() {
    widget.controlador.removeListener(_aoMudar);
    _ticker.dispose();
    _tempo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return SizedBox(
      height: PautaMetronomo.altura,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: PintorPauta(
            tempo: _tempo,
            compasso: widget.controlador.compassoTocando,
            cores: cores,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.2),
          ),
        ),
      ),
    );
  }
}

/// Desenha a pauta no [tempo] dado (null: parada, no começo).
class PintorPauta extends CustomPainter {
  PintorPauta({
    required this.tempo,
    required this.compasso,
    required this.cores,
    required this.textScaler,
  }) : super(repaint: tempo);

  final ValueNotifier<double?> tempo;
  final Compasso compasso;
  final CoresOpenTuner cores;
  final TextScaler textScaler;

  /// Onde fica o cursor, em fração da largura.
  static const fracaoCursor = 0.31;

  /// A coluna de cada tempo vai do instante do tempo até o próximo: o cursor
  /// fica dentro da coluna acesa o tempo todo. A nota vem este tanto depois do
  /// começo da coluna, para o cursor encostar nela no clique.
  static const recuoNota = 9.0;

  // Linhas da pauta (a do meio é a das notas) e alturas fixas do desenho.
  static const _linhas = [54.0, 64.0, 74.0, 84.0, 94.0];
  static const _linhaNota = 74.0;

  @override
  void paint(Canvas canvas, Size size) {
    final c = compasso;
    final n = c.tempos;
    final acentos = c.acentos;
    final tocando = tempo.value != null;
    final pos = tempo.value ?? 0;
    final atual = pos.floor();
    final sp = c.unidade == 8 ? 40.0 : 62.0;
    final px = size.width * fracaoCursor;
    // Onde começa a coluna do tempo k; a nota fica [recuoNota] depois.
    double xDe(int k) => px + (k - pos) * sp;
    double notaDe(int k) => xDe(k) + recuoNota;
    final k0 = math.max(0, atual - (px / sp).ceil() - 1);
    final k1 = atual + ((size.width - px) / sp).ceil() + 1;
    final compassoAtual = tocando ? atual ~/ n : 0;

    // Colunas dos tempos.
    for (var k = k0; k <= k1; k++) {
      final x = xDe(k);
      final ativo = tocando && k == atual;
      final alfa = ativo
          ? 0.17
          : k ~/ n == compassoAtual
          ? 0.075
          : 0.035;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 1.5, 34, sp - 3, 66),
          const Radius.circular(7),
        ),
        Paint()..color = cores.accent.withValues(alpha: alfa),
      );
    }

    // Linhas.
    final linha = Paint()
      ..color = cores.textoSecundario.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (final y in _linhas) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linha);
    }

    // Barras de compasso e o número de cada compasso.
    final barra = Paint()
      ..color = cores.texto
      ..strokeWidth = 2.2;
    for (var k = k0; k <= k1; k++) {
      if (k % n != 0) continue;
      final x = xDe(k);
      if (k > 0) canvas.drawLine(Offset(x, 54), Offset(x, 94), barra);
      _texto(
        canvas,
        '${k ~/ n + 1}',
        Offset(x + 3, 0),
        TextStyle(
          fontFamily: familiaDisplay,
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: cores.textoSecundario,
        ),
      );
    }

    // Notas.
    for (var k = k0; k <= k1; k++) {
      final x = notaDe(k);
      final ativo = tocando && k == atual;
      final passada = tocando && k < atual;
      final cor = (ativo ? cores.accent : cores.texto).withValues(
        alpha: passada ? 0.35 : 1,
      );
      if (ativo) {
        canvas.drawCircle(
          Offset(x, _linhaNota),
          14,
          Paint()..color = cores.accent.withValues(alpha: 0.2),
        );
      }
      canvas
        ..save()
        ..translate(x, _linhaNota)
        ..rotate(-20 * math.pi / 180)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 13.6, height: 10),
          Paint()..color = cor,
        )
        ..restore();
      final haste = x + 5.8;
      canvas.drawLine(
        Offset(haste, _linhaNota - 1),
        Offset(haste, 41),
        Paint()
          ..color = cor
          ..strokeWidth = 1.7,
      );
      final acento = acentos[k % n];
      if (acento != Acento.normal) {
        final a = acento == Acento.forte ? 5.5 : 4.0;
        canvas.drawPath(
          Path()
            ..moveTo(x - a, 30 - a * 0.6)
            ..lineTo(x + a, 30)
            ..lineTo(x - a, 30 + a * 0.6),
          Paint()
            ..color = cor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
    }

    // Colcheias ligadas por grupo.
    if (c.unidade == 8) {
      for (var m = k0 ~/ n; m <= k1 ~/ n; m++) {
        var inicio = 0;
        for (final grupo in c.grupos) {
          final ki = m * n + inicio;
          final kf = ki + grupo - 1;
          inicio += grupo;
          final x1 = notaDe(ki) + 5.8;
          final x2 = notaDe(kf) + 5.8;
          canvas.drawRect(
            Rect.fromLTWH(x1 - 0.85, 40, x2 - x1 + 1.7, 5),
            Paint()
              ..color = cores.texto.withValues(
                alpha: tocando && kf < atual ? 0.35 : 1,
              ),
          );
        }
      }
    }

    // Esmaecido à esquerda, sob a clave e a fórmula de compasso.
    final esmaecer = Rect.fromLTWH(0, 0, px - 28, size.height);
    canvas.drawRect(
      esmaecer,
      Paint()
        ..shader = LinearGradient(
          stops: const [0.55, 1],
          colors: [cores.superficie, cores.superficie.withValues(alpha: 0)],
        ).createShader(esmaecer),
    );

    // Clave de percussão e fórmula de compasso.
    final tinta = Paint()..color = cores.texto;
    canvas
      ..drawRect(const Rect.fromLTWH(12, 64, 3, 20), tinta)
      ..drawRect(const Rect.fromLTWH(18, 64, 3, 20), tinta);
    final formula = TextStyle(
      fontFamily: familiaDisplay,
      fontWeight: FontWeight.w700,
      fontSize: 25,
      height: 1,
      color: cores.texto,
    );
    _texto(canvas, '$n', const Offset(40, 64), formula, centro: true);
    _texto(canvas, '${c.unidade}', const Offset(40, 84), formula, centro: true);

    // Cursor fixo.
    final cursor = Paint()..color = cores.accent;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(px - 1.5, 28, 3, 82),
          const Radius.circular(1.5),
        ),
        cursor,
      )
      ..drawPath(
        Path()
          ..moveTo(px - 7, 22)
          ..lineTo(px + 7, 22)
          ..lineTo(px, 30)
          ..close(),
        cursor,
      );

    // As luzes dos tempos, embaixo.
    final passo = n > 8 ? 13.0 : 18.0;
    final tempoAtual = tocando ? atual % n : -1;
    for (var b = 0; b < n; b++) {
      canvas.drawCircle(
        Offset(size.width / 2 + (b - (n - 1) / 2) * passo, 122),
        acentos[b] == Acento.forte ? 4.5 : 3.5,
        Paint()..color = b == tempoAtual ? cores.accent : cores.grade,
      );
    }
  }

  /// Escreve [texto] com o canto de cima em [origem] (ou centrado nela, na
  /// horizontal e na vertical, com [centro]).
  void _texto(
    Canvas canvas,
    String texto,
    Offset origem,
    TextStyle estilo, {
    bool centro = false,
  }) {
    final pintor = TextPainter(
      text: TextSpan(text: texto, style: estilo),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final o = centro
        ? origem - Offset(pintor.width / 2, pintor.height / 2)
        : origem;
    pintor
      ..paint(canvas, o)
      ..dispose();
  }

  @override
  bool shouldRepaint(PintorPauta antigo) =>
      antigo.cores != cores ||
      antigo.compasso != compasso ||
      antigo.textScaler != textScaler;
}
