import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../app/idioma.dart';
import '../../app/tema.dart';
import '../../dados/ajustes.dart';
import '../../dominio/estado_corda.dart';
import '../../dominio/sensibilidade.dart';
import '../afinador/controlador_afinador.dart';
import '../afinador/grafico.dart';
import 'segmentos.dart';

/// A tolerância e a sensibilidade do microfone, com o afinador ao vivo
/// embaixo de cada uma para mostrar o efeito (RF-17).
class AjustesEscuta extends StatelessWidget {
  const AjustesEscuta({
    super.key,
    required this.ajustes,
    required this.controlador,
  });

  final Ajustes ajustes;
  final ControladorAfinador controlador;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    final noPadrao = ajustes.escutaNoPadrao;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Tolerancia(ajustes: ajustes),
        const SizedBox(height: 10),
        _PreviaTolerancia(ajustes: ajustes, controlador: controlador),
        const SizedBox(height: 18),
        _Sensibilidade(ajustes: ajustes, controlador: controlador),
        const SizedBox(height: 6),
        TextButton.icon(
          key: const Key('restaurar-escuta'),
          onPressed: noPadrao ? null : ajustes.restaurarEscuta,
          style: TextButton.styleFrom(
            foregroundColor: cores.accent,
            minimumSize: const Size(0, 48),
          ),
          icon: const Icon(Icons.replay_rounded, size: 20),
          label: Text(
            textos.restaurarEscuta,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Título à esquerda e o valor escolhido à direita.
class _Cabecalho extends StatelessWidget {
  const _Cabecalho({
    required this.titulo,
    required this.valor,
    required this.chave,
  });

  final String titulo;
  final String valor;
  final String chave;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              titulo,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: cores.texto,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          valor,
          key: Key(chave),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: cores.texto,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _Tolerancia extends StatelessWidget {
  const _Tolerancia({required this.ajustes});

  final Ajustes ajustes;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    final cents = ajustes.precisao.cents;
    void mudar(int valor) => ajustes.precisao = Precisao(valor);

    Widget botao(
      IconData icone,
      String rotulo,
      int passo,
      bool ativo,
    ) => IconButton(
      key: Key('tolerancia-passo$passo'),
      onPressed: ativo ? () => mudar(cents + passo) : null,
      tooltip: rotulo,
      icon: Icon(icone),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        backgroundColor: cores.superficieAlta,
        disabledBackgroundColor: cores.superficieAlta,
        foregroundColor: cores.texto,
        disabledForegroundColor: cores.textoSecundario.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Cabecalho(
          titulo: textos.tolerancia,
          valor: textos.toleranciaCents('$cents'),
          chave: 'tolerancia-valor',
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            botao(
              Icons.remove_rounded,
              textos.diminuirTolerancia,
              -1,
              cents > toleranciaMinima,
            ),
            Expanded(
              child: Slider(
                key: const Key('tolerancia'),
                min: toleranciaMinima.toDouble(),
                max: toleranciaMaxima.toDouble(),
                divisions: toleranciaMaxima - toleranciaMinima,
                value: cents.toDouble(),
                activeColor: cores.accent,
                inactiveColor: cores.grade,
                semanticFormatterCallback: (valor) =>
                    textos.toleranciaCents('${valor.round()}'),
                onChanged: (valor) => mudar(valor.round()),
              ),
            ),
            botao(
              Icons.add_rounded,
              textos.aumentarTolerancia,
              1,
              cents < toleranciaMaxima,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Segmentos<int>(
          chave: 'tolerancia',
          valor: cents,
          opcoes: {
            Precisao.fina.cents: textos.precisaoFina,
            Precisao.normal.cents: textos.precisaoNormal,
          },
          aoEscolher: mudar,
        ),
      ],
    );
  }
}

/// Uma miniatura do indicador, ao vivo: a faixa em que a corda conta como
/// afinada, os limites em que o ✓ apaga e onde a corda está agora.
class _PreviaTolerancia extends StatelessWidget {
  const _PreviaTolerancia({required this.ajustes, required this.controlador});

  final Ajustes ajustes;
  final ControladorAfinador controlador;

  /// Cents do centro a cada borda.
  static const escala = 25.0;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final idioma = Localizations.localeOf(context).toLanguageTag();
    final saida = NumberFormat('0.#', idioma).format(ajustes.precisao.saida);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: ColoredBox(
              color: cores.fundo,
              child: SizedBox(
                height: 56,
                child: ValueListenableBuilder<LeituraTela>(
                  valueListenable: controlador.leitura,
                  builder: (context, leitura, _) => CustomPaint(
                    painter: _PintorPrevia(
                      precisao: ajustes.precisao,
                      leitura: leitura,
                      cores: cores,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          context.textos.toleranciaSaida(saida),
          style: TextStyle(fontSize: 13, color: cores.textoSecundario),
        ),
      ],
    );
  }
}

class _PintorPrevia extends CustomPainter {
  _PintorPrevia({
    required this.precisao,
    required this.leitura,
    required this.cores,
  });

  final Precisao precisao;
  final LeituraTela leitura;
  final CoresOpenTuner cores;

  @override
  void paint(Canvas canvas, Size size) {
    const raio = 17.0;
    final meio = size.height / 2;
    final alcance = size.width / 2 - raio - 6;
    double xDe(double cents) =>
        size.width / 2 +
        (cents / _PreviaTolerancia.escala).clamp(-1.0, 1.0) * alcance;

    final tolerancia = precisao.tolerancia;
    canvas.drawRect(
      Rect.fromLTRB(xDe(-tolerancia), 0, xDe(tolerancia), size.height),
      Paint()..color = cores.afinado.withValues(alpha: 0.16),
    );
    final tracejado = Paint()
      ..color = cores.afinado.withValues(alpha: 0.7)
      ..strokeWidth = 1.5;
    for (final x in [xDe(-precisao.saida), xDe(precisao.saida)]) {
      for (var y = 6.0; y < size.height - 6; y += 7) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 4), tracejado);
      }
    }
    final afinada = leitura.estado == EstadoCorda.afinada;
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      Paint()
        ..color = afinada ? cores.afinado : cores.grade
        ..strokeWidth = 2,
    );

    final cor = switch (leitura.estado) {
      EstadoCorda.afinada => cores.afinado,
      EstadoCorda.perto => cores.perto,
      EstadoCorda.longe => cores.longe,
      null => null,
    };
    final centro = Offset(xDe(leitura.ehOciosa ? 0 : leitura.cents), meio);
    if (cor == null) {
      canvas
        ..drawCircle(centro, raio, Paint()..color = cores.superficie)
        ..drawCircle(
          centro,
          raio - 1,
          Paint()
            ..color = cores.textoSecundario
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      return;
    }
    canvas.drawCircle(centro, raio, Paint()..color = cor);
    if (afinada) {
      canvas.drawPath(
        Path()
          ..moveTo(centro.dx - 6, meio)
          ..lineTo(centro.dx - 1.5, meio + 5)
          ..lineTo(centro.dx + 7, meio - 5),
        Paint()
          ..color = cores.superficie
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      return;
    }
    final numero = TextPainter(
      text: TextSpan(
        text: centsComSinal(leitura.numero),
        style: TextStyle(
          fontFamily: familiaTexto,
          // Três dígitos só cabem no círculo com letra menor.
          fontSize: leitura.numero.abs() < 100 ? 13 : 11,
          fontWeight: FontWeight.w800,
          color: cores.superficie,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    numero
      ..paint(canvas, centro - Offset(numero.width / 2, numero.height / 2))
      ..dispose();
  }

  @override
  bool shouldRepaint(_PintorPrevia antigo) =>
      antigo.precisao != precisao ||
      antigo.leitura != leitura ||
      antigo.cores != cores;
}

class _Sensibilidade extends StatelessWidget {
  const _Sensibilidade({required this.ajustes, required this.controlador});

  final Ajustes ajustes;
  final ControladorAfinador controlador;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    final idioma = Localizations.localeOf(context).toLanguageTag();
    // Sinal de menos de verdade, como nos cents do indicador.
    String emDb(num db) => textos.limiarDb(
      NumberFormat('0', idioma).format(db).replaceFirst('-', '−'),
    );
    final secundario = TextStyle(fontSize: 13, color: cores.textoSecundario);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Cabecalho(
          titulo: textos.sensibilidade,
          valor: emDb(ajustes.limiarDb),
          chave: 'limiar-valor',
        ),
        const SizedBox(height: 2),
        Text(textos.sensibilidadeDescricao, style: secundario),
        const SizedBox(height: 10),
        _Medidor(
          ajustes: ajustes,
          controlador: controlador,
          formatar: (valor) => emDb(valor.round()),
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(textos.maisSensivel, style: secundario)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  textos.menosSensivel,
                  textAlign: TextAlign.end,
                  style: secundario,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        ListenableBuilder(
          listenable: Listenable.merge([controlador, controlador.nivel]),
          builder: (context, _) {
            final escutando = controlador.escutando;
            final passa =
                escutando &&
                controlador.nivel.value >= rmsDeDb(ajustes.limiarDb);
            return Row(
              children: [
                Icon(
                  escutando ? Icons.mic_none_rounded : Icons.mic_off_outlined,
                  size: 18,
                  color: passa ? cores.accent : cores.textoSecundario,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    !escutando
                        ? textos.microfoneParado
                        : passa
                        ? textos.microfoneEscutando
                        : textos.microfoneIgnorando,
                    key: const Key('microfone-estado'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: passa ? cores.texto : cores.textoSecundario,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// O nível do microfone ao vivo, com o limiar por cima: o que fica à
/// esquerda dele (hachurado) é ignorado. Arrastar move o limiar.
class _Medidor extends StatelessWidget {
  const _Medidor({
    required this.ajustes,
    required this.controlador,
    required this.formatar,
  });

  final Ajustes ajustes;
  final ControladorAfinador controlador;
  final String Function(double db) formatar;

  /// A escala do medidor, em dB: mais larga que a do limiar, para o som forte
  /// ainda se mexer à direita dele.
  static const _de = -66.0;
  static const _ate = -14.0;
  static const _raioPino = 12.0;

  static double fracao(double db) =>
      ((db - _de) / (_ate - _de)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return SizedBox(
      height: 48,
      child: LayoutBuilder(
        builder: (context, limites) {
          final largura = limites.maxWidth;
          // O controle deslizante ocupa só a faixa do limiar, com o pino
          // exatamente sobre a escala do medidor.
          final inicio = fracao(limiarMinimoDb.toDouble()) * largura;
          final fim = fracao(limiarMaximoDb.toDouble()) * largura;
          return Stack(
            children: [
              Positioned.fill(
                child: ValueListenableBuilder<double>(
                  valueListenable: controlador.nivel,
                  builder: (context, nivel, _) => CustomPaint(
                    painter: _PintorMedidor(
                      nivel: fracao(dbDeRms(nivel)),
                      limiar: fracao(ajustes.limiarDb.toDouble()),
                      cores: cores,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: inicio,
                width: fim - inicio,
                top: 0,
                bottom: 0,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 0,
                    padding: EdgeInsets.zero,
                    thumbColor: cores.texto,
                    overlayColor: cores.texto.withValues(alpha: 0.1),
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: _raioPino,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: _raioPino,
                    ),
                    activeTrackColor: Colors.transparent,
                    inactiveTrackColor: Colors.transparent,
                  ),
                  child: Slider(
                    key: const Key('limiar'),
                    min: limiarMinimoDb.toDouble(),
                    max: limiarMaximoDb.toDouble(),
                    value: ajustes.limiarDb.toDouble(),
                    semanticFormatterCallback: formatar,
                    onChanged: (valor) => ajustes.limiarDb = valor.round(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PintorMedidor extends CustomPainter {
  _PintorMedidor({
    required this.nivel,
    required this.limiar,
    required this.cores,
  });

  /// Em fração da largura.
  final double nivel, limiar;
  final CoresOpenTuner cores;

  @override
  void paint(Canvas canvas, Size size) {
    final x = limiar * size.width;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(13)),
      )
      ..drawRect(Offset.zero & size, Paint()..color = cores.fundo)
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, x, size.height));
    final hachura = Paint()
      ..color = cores.grade
      ..strokeWidth = 4;
    for (var i = -size.height; i < x; i += 11) {
      canvas.drawLine(
        Offset(i, size.height),
        Offset(i + size.height, 0),
        hachura,
      );
    }
    canvas.restore();

    final comprimento = nivel * size.width;
    if (comprimento > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, size.height / 2 - 8, math.max(comprimento, 8), 16),
          const Radius.circular(8),
        ),
        Paint()..color = nivel >= limiar ? cores.accent : cores.textoSecundario,
      );
    }
    canvas
      ..drawRect(
        Rect.fromLTWH(x - 1.5, 0, 3, size.height),
        Paint()..color = cores.texto,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PintorMedidor antigo) =>
      antigo.nivel != nivel || antigo.limiar != limiar || antigo.cores != cores;
}
