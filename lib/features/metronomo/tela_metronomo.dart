import 'package:flutter/material.dart';

import '../../app/idioma.dart';
import '../../app/tema.dart';
import '../../dominio/metronomo.dart';
import '../../l10n/textos.dart';
import 'controlador_metronomo.dart';
import 'pauta.dart';

/// O conteúdo da ferramenta Metrônomo, abaixo do topo e do seletor: a pauta
/// rolando, o andamento (tambor de números, atalhos com os nomes italianos),
/// o compasso e os botões TAP, tocar e som.
class ConteudoMetronomo extends StatelessWidget {
  const ConteudoMetronomo({super.key, required this.controlador});

  final ControladorMetronomo controlador;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controlador,
      builder: (context, _) => LayoutBuilder(
        // Em tela baixa, rola; em tela alta, os botões descem para o pé.
        builder: (context, restricoes) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: restricoes.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  const SizedBox(height: 14),
                  _Pauta(controlador: controlador),
                  const SizedBox(height: 10),
                  TamborAndamento(controlador: controlador),
                  _NomeAndamento(controlador: controlador),
                  const SizedBox(height: 10),
                  AtalhosAndamento(controlador: controlador),
                  const SizedBox(height: 16),
                  SeletorCompasso(controlador: controlador),
                  const Spacer(),
                  const SizedBox(height: 16),
                  _Controles(controlador: controlador),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A faixa da pauta, de borda a borda, com a descrição para o leitor de tela.
class _Pauta extends StatelessWidget {
  const _Pauta({required this.controlador});

  final ControladorMetronomo controlador;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    return Semantics(
      label: textos.pautaDescricao(controlador.compasso.rotulo),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cores.superficie,
          border: Border.symmetric(horizontal: BorderSide(color: cores.grade)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: PautaMetronomo(controlador: controlador),
        ),
      ),
    );
  }
}

/// O andamento num tambor de números que se arrasta para cima e para baixo,
/// entre os botões − e +.
class TamborAndamento extends StatefulWidget {
  const TamborAndamento({super.key, required this.controlador});

  final ControladorMetronomo controlador;

  /// Distância entre dois números do tambor.
  static const passo = 40.0;

  /// Quanto o dedo anda para mudar 1 BPM.
  static const pixelsPorBpm = 14.0;

  @override
  State<TamborAndamento> createState() => _TamborAndamentoState();
}

class _TamborAndamentoState extends State<TamborAndamento> {
  /// O BPM com fração enquanto o dedo arrasta; null parado.
  double? _arrastando;

  double get _valor => _arrastando ?? widget.controlador.bpm.toDouble();

  void _comecar(DragStartDetails _) =>
      setState(() => _arrastando = widget.controlador.bpm.toDouble());

  void _mover(DragUpdateDetails detalhes) {
    final novo = (_valor - detalhes.delta.dy / TamborAndamento.pixelsPorBpm)
        .clamp(bpmMinimo.toDouble(), bpmMaximo.toDouble());
    setState(() => _arrastando = novo);
    widget.controlador.definirBpm(novo.round());
  }

  void _soltar([Object? _]) {
    final valor = _arrastando;
    if (valor == null) return;
    widget.controlador.definirBpm(valor.round());
    setState(() => _arrastando = null);
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    final controlador = widget.controlador;
    final valor = _valor;
    final centro = valor.round();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _BotaoRedondo(
          chave: const Key('bpm-menos'),
          dica: textos.maisDevagar,
          aoTocar: () => controlador.mudarBpm(-1),
          tamanho: 48,
          child: Icon(Icons.remove_rounded, color: cores.texto),
        ),
        const SizedBox(width: 14),
        Semantics(
          slider: true,
          label: textos.andamento,
          value: textos.batidasPorMinuto(controlador.bpm),
          increasedValue: textos.batidasPorMinuto(
            limitarBpm(controlador.bpm + 1),
          ),
          decreasedValue: textos.batidasPorMinuto(
            limitarBpm(controlador.bpm - 1),
          ),
          onIncrease: () => controlador.mudarBpm(1),
          onDecrease: () => controlador.mudarBpm(-1),
          excludeSemantics: true,
          child: GestureDetector(
            key: const Key('tambor-bpm'),
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: _comecar,
            onVerticalDragUpdate: _mover,
            onVerticalDragEnd: _soltar,
            onVerticalDragCancel: _soltar,
            child: SizedBox(
              width: 170,
              height: 160,
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned(
                      left: 10,
                      right: 10,
                      top: 54,
                      height: 52,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: cores.superficie,
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                    for (var b = centro - 3; b <= centro + 3; b++)
                      if (b >= bpmMinimo && b <= bpmMaximo)
                        _numero(b, b - valor, cores),
                    _esmaecer(cores, Alignment.topCenter),
                    _esmaecer(cores, Alignment.bottomCenter),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        _BotaoRedondo(
          chave: const Key('bpm-mais'),
          dica: textos.maisRapido,
          aoTocar: () => controlador.mudarBpm(1),
          tamanho: 48,
          child: Icon(Icons.add_rounded, color: cores.texto),
        ),
      ],
    );
  }

  Widget _numero(int bpm, double distancia, CoresOpenTuner cores) {
    final d = distancia.abs().clamp(0.0, 3.0);
    return Positioned(
      left: 0,
      right: 0,
      top: 80 + distancia * TamborAndamento.passo - 30,
      height: 60,
      child: Center(
        child: Opacity(
          opacity: (1 - d * 0.38).clamp(0.0, 1.0),
          child: MediaQuery.withNoTextScaling(
            child: Text(
              '$bpm',
              key: d < 0.5 ? const Key('bpm-atual') : null,
              style: TextStyle(
                fontFamily: familiaDisplay,
                fontWeight: FontWeight.w600,
                fontSize: 58 - d * 14,
                height: 1,
                letterSpacing: -1.5,
                color: cores.texto,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _esmaecer(CoresOpenTuner cores, Alignment lado) => Positioned(
    left: 0,
    right: 0,
    top: lado == Alignment.topCenter ? 0 : null,
    bottom: lado == Alignment.bottomCenter ? 0 : null,
    height: 36,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: lado,
            end: -lado,
            colors: [cores.fundo, cores.fundo.withValues(alpha: 0)],
          ),
        ),
      ),
    ),
  );
}

/// "BPM" e o nome italiano do andamento atual.
class _NomeAndamento extends StatelessWidget {
  const _NomeAndamento({required this.controlador});

  final ControladorMetronomo controlador;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            textos.bpm,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: cores.textoSecundario,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            textos.nomeAndamento(controlador.andamento.name),
            style: TextStyle(
              fontFamily: familiaDisplay,
              fontWeight: FontWeight.w500,
              fontSize: 17,
              color: cores.accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// Os andamentos com nome, de Grave a Prestissimo, numa fila que rola para
/// os lados sem barra de rolagem; as bordas esmaecem para mostrar que há
/// mais. O do andamento atual fica marcado, e a fila rola até ele.
class AtalhosAndamento extends StatefulWidget {
  const AtalhosAndamento({super.key, required this.controlador});

  final ControladorMetronomo controlador;

  @override
  State<AtalhosAndamento> createState() => _AtalhosAndamentoState();
}

class _AtalhosAndamentoState extends State<AtalhosAndamento> {
  final _chaves = {for (final a in Andamento.values) a: GlobalKey()};
  Andamento? _mostrado;

  @override
  void initState() {
    super.initState();
    _mostrarAtual(animar: false);
  }

  @override
  void didUpdateWidget(AtalhosAndamento antigo) {
    super.didUpdateWidget(antigo);
    _mostrarAtual(animar: true);
  }

  /// Depois do quadro, rola a fila até o andamento atual, se ele mudou.
  void _mostrarAtual({required bool animar}) {
    final atual = widget.controlador.andamento;
    if (atual == _mostrado) return;
    _mostrado = atual;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexto = _chaves[atual]?.currentContext;
      if (!mounted || contexto == null) return;
      Scrollable.ensureVisible(
        contexto,
        alignment: 0.5,
        duration: animar ? const Duration(milliseconds: 250) : Duration.zero,
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    final atual = widget.controlador.andamento;
    return Semantics(
      container: true,
      label: textos.andamentos,
      child: SizedBox(
        height: 48,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            stops: [0, 0.05, 0.9, 1],
          ).createShader(r),
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false, overscroll: false),
            child: SingleChildScrollView(
              key: const Key('atalhos-andamento'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  for (final a in Andamento.values) ...[
                    if (a != Andamento.values.first) const SizedBox(width: 6),
                    _atalho(a, a == atual, cores, textos),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _atalho(
    Andamento a,
    bool marcado,
    CoresOpenTuner cores,
    Textos textos,
  ) {
    return Semantics(
      key: _chaves[a],
      button: true,
      selected: marcado,
      child: Material(
        color: marcado ? cores.superficie : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: marcado ? cores.accent : cores.grade,
            width: marcado ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          key: Key('andamento-${a.name}'),
          customBorder: const StadiumBorder(),
          onTap: () => widget.controlador.definirBpm(a.bpm),
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Text.rich(
                  TextSpan(
                    text: textos.nomeAndamento(a.name),
                    children: [
                      TextSpan(
                        text: ' ${a.bpm}',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: cores.textoSecundario,
                        ),
                      ),
                    ],
                  ),
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: cores.texto,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O compasso num controle deslizante de oito paradas (2/4 a 12/8), com o
/// rótulo de cada parada embaixo.
class SeletorCompasso extends StatelessWidget {
  const SeletorCompasso({super.key, required this.controlador});

  final ControladorMetronomo controlador;

  static const _polegar = 24.0;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    final indice = controlador.indiceCompasso;
    final ultimo = compassos.length - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    textos.compasso.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      color: cores.textoSecundario,
                    ),
                  ),
                ),
                Text(
                  controlador.compasso.rotulo,
                  style: TextStyle(
                    fontFamily: familiaDisplay,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: cores.texto,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            slider: true,
            label: textos.compasso,
            value: controlador.compasso.rotulo,
            increasedValue: indice < ultimo
                ? compassos[indice + 1].rotulo
                : null,
            decreasedValue: indice > 0 ? compassos[indice - 1].rotulo : null,
            onIncrease: indice < ultimo
                ? () => controlador.definirCompasso(indice + 1)
                : null,
            onDecrease: indice > 0
                ? () => controlador.definirCompasso(indice - 1)
                : null,
            excludeSemantics: true,
            child: Builder(
              // Sem LayoutBuilder (a coluna da tela mede a altura intrínseca):
              // a largura vem da caixa já desenhada, no toque.
              builder: (caixa) {
                int indiceEm(Offset local) {
                  final largura =
                      (caixa.findRenderObject()! as RenderBox).size.width;
                  final util = largura - _polegar;
                  return ((local.dx - _polegar / 2) / util * ultimo)
                      .round()
                      .clamp(0, ultimo);
                }

                return GestureDetector(
                  key: const Key('seletor-compasso'),
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) =>
                      controlador.definirCompasso(indiceEm(d.localPosition)),
                  onHorizontalDragUpdate: (d) =>
                      controlador.definirCompasso(indiceEm(d.localPosition)),
                  child: SizedBox(
                    height: 64,
                    child: Stack(
                      children: [
                        Positioned(
                          left: _polegar / 2,
                          right: _polegar / 2,
                          top: 21,
                          height: 6,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: cores.grade,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                        for (var i = 0; i <= ultimo; i++) ...[
                          _naParada(
                            i / ultimo,
                            top: 19,
                            largura: 10,
                            altura: 10,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i <= indice ? cores.accent : cores.grade,
                              ),
                              child: const SizedBox.square(dimension: 10),
                            ),
                          ),
                          _naParada(
                            i / ultimo,
                            top: 42,
                            largura: 48,
                            altura: 20,
                            child: Text(
                              compassos[i].rotulo,
                              textAlign: TextAlign.center,
                              textScaler: MediaQuery.textScalerOf(
                                context,
                              ).clamp(maxScaleFactor: 1.2),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: i == indice
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: i == indice
                                    ? cores.texto
                                    : cores.textoSecundario,
                              ),
                            ),
                          ),
                        ],
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 12,
                          height: _polegar,
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 120),
                            curve: Curves.easeOut,
                            alignment: Alignment(-1 + 2 * indice / ultimo, 0),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: cores.accent,
                              ),
                              child: const SizedBox.square(dimension: _polegar),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Põe [child] (de [largura] fixa) centrado na parada que fica na
  /// [fracao] da trilha, a [top] do alto.
  Widget _naParada(
    double fracao, {
    required double top,
    required double largura,
    required double altura,
    required Widget child,
  }) => Positioned(
    left: _polegar / 2,
    right: _polegar / 2,
    top: top,
    height: altura,
    child: Align(
      alignment: Alignment(-1 + 2 * fracao, 0),
      child: SizedBox(
        width: 0,
        child: OverflowBox(minWidth: largura, maxWidth: largura, child: child),
      ),
    ),
  );
}

/// TAP, tocar/parar e som ligado/desligado.
class _Controles extends StatelessWidget {
  const _Controles({required this.controlador});

  final ControladorMetronomo controlador;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 34),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _BotaoRedondo(
            chave: const Key('tap'),
            dica: textos.tapDescricao,
            aoTocar: controlador.tocarNoRitmo,
            tamanho: 68,
            child: ExcludeSemantics(
              child: Text(
                textos.tap,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.2),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: cores.texto,
                ),
              ),
            ),
          ),
          _BotaoRedondo(
            chave: const Key('tocar-metronomo'),
            dica: controlador.tocando
                ? textos.pararMetronomo
                : textos.tocarMetronomo,
            aoTocar: controlador.alternar,
            tamanho: 92,
            cor: cores.texto,
            sombra: true,
            child: Icon(
              controlador.tocando
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              size: 44,
              color: cores.fundo,
            ),
          ),
          _BotaoRedondo(
            chave: const Key('som-metronomo'),
            dica: controlador.comSom ? textos.desligarSom : textos.ligarSom,
            aoTocar: controlador.alternarSom,
            tamanho: 68,
            child: Icon(
              controlador.comSom
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded,
              size: 28,
              color: cores.texto,
            ),
          ),
        ],
      ),
    );
  }
}

/// Um botão redondo com dica (tooltip e leitor de tela).
class _BotaoRedondo extends StatelessWidget {
  const _BotaoRedondo({
    required this.chave,
    required this.dica,
    required this.aoTocar,
    required this.tamanho,
    required this.child,
    this.cor,
    this.sombra = false,
  });

  final Key chave;
  final String dica;
  final VoidCallback aoTocar;
  final double tamanho;
  final Widget child;
  final Color? cor;
  final bool sombra;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Tooltip(
      message: dica,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: dica,
        child: Material(
          color: cor ?? cores.superficieAlta,
          shape: const CircleBorder(),
          elevation: sombra ? 4 : 0,
          shadowColor: cores.texto.withValues(alpha: 0.4),
          child: InkWell(
            key: chave,
            customBorder: const CircleBorder(),
            onTap: aoTocar,
            child: SizedBox.square(
              dimension: tamanho,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
