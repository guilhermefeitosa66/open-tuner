import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../app/idioma.dart';
import '../../app/tema.dart';
import '../../audio/fonte_audio.dart';
import '../../audio/som_metronomo.dart';
import '../../audio/tocador.dart';
import '../../dados/ajustes.dart';
import '../../dados/preferencias.dart';
import '../../dominio/estado_corda.dart';
import '../ajustes/folha_ajustes.dart';
import '../metronomo/controlador_metronomo.dart';
import '../metronomo/tela_metronomo.dart';
import 'cabeca_instrumento.dart';
import 'controlador_afinador.dart';
import 'desenhos.dart';
import 'folhas.dart';
import 'grafico.dart';
import 'nomes.dart';

/// A tela do aplicativo: o topo, o seletor entre afinador e metrônomo, e a
/// ferramenta escolhida embaixo (seção 1 dos requisitos).
///
/// Cria o [ControladorAfinador] e o [ControladorMetronomo] e liga os dois ao
/// ciclo de vida: o microfone só fica aberto com o afinador à vista e o app
/// em primeiro plano (RF-01), e o metrônomo só toca à vista.
class TelaAfinador extends StatefulWidget {
  const TelaAfinador({
    super.key,
    required this.fonte,
    required this.preferencias,
    required this.ajustes,
    required this.versao,
    this.definirTelaLigada,
    this.vibrar,
    this.tocador,
    this.somMetronomo,
    this.relogioMetronomo,
  });

  final FonteAudio fonte;
  final Preferencias preferencias;
  final Ajustes ajustes;
  final String versao;
  final DefinirTelaLigada? definirTelaLigada;
  final Future<void> Function()? vibrar;
  final Tocador? tocador;
  final SomMetronomo? somMetronomo;
  final Relogio? relogioMetronomo;

  @override
  State<TelaAfinador> createState() => _TelaAfinadorState();
}

class _TelaAfinadorState extends State<TelaAfinador> {
  late final ControladorAfinador _controlador;
  late final ControladorMetronomo _metronomo;
  late final AppLifecycleListener _ciclo;
  late Ferramenta _ferramenta = widget.preferencias.ferramenta;

  bool get _noAfinador => _ferramenta == Ferramenta.afinador;

  @override
  void initState() {
    super.initState();
    _controlador = ControladorAfinador(
      fonte: widget.fonte,
      preferencias: widget.preferencias,
      ajustes: widget.ajustes,
      definirTelaLigada: widget.definirTelaLigada,
      vibrar: widget.vibrar,
      tocador: widget.tocador,
    );
    _metronomo = ControladorMetronomo(
      preferencias: widget.preferencias,
      ajustes: widget.ajustes,
      som: widget.somMetronomo,
      relogio: widget.relogioMetronomo,
      definirTelaLigada: widget.definirTelaLigada,
    );
    // O pedido de permissão do sistema deixa o app "inativo" por um
    // instante, sem ir para segundo plano: só a pausa de verdade solta o
    // microfone, e a volta reconfere a permissão (que pode ter mudado nas
    // configurações).
    _ciclo = AppLifecycleListener(
      onResume: _mostrarFerramenta,
      onPause: () {
        unawaited(_controlador.pausar());
        _metronomo.esconder();
      },
    );
    _mostrarFerramenta();
  }

  /// Liga a ferramenta à vista: o afinador volta a escutar, ou o metrônomo
  /// fica pronto (parado, até o toque em tocar).
  void _mostrarFerramenta() {
    if (_noAfinador) {
      unawaited(_controlador.retomar());
    } else {
      _metronomo.mostrar();
    }
  }

  void _trocarFerramenta(Ferramenta nova) {
    if (nova == _ferramenta) return;
    setState(() => _ferramenta = nova);
    widget.preferencias.ferramenta = nova;
    if (_noAfinador) {
      _metronomo.esconder();
    } else {
      // O microfone fecha antes: o metrônomo não deve ser escutado.
      unawaited(_controlador.pausar());
    }
    _mostrarFerramenta();
  }

  @override
  void dispose() {
    _ciclo.dispose();
    _controlador.dispose();
    _metronomo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Scaffold(
      backgroundColor: cores.fundo,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_controlador, widget.ajustes]),
          builder: (context, _) => Column(
            children: [
              _Topo(
                controlador: _controlador,
                mostrarAuto: _noAfinador,
                aoAbrirAjustes: () => _abrirAjustes(context),
              ),
              SeletorFerramenta(
                ferramenta: _ferramenta,
                aoEscolher: _trocarFerramenta,
              ),
              if (_noAfinador) ...[
                Expanded(child: _AreaAfinador(controlador: _controlador)),
                _BarraInferior(controlador: _controlador),
              ] else
                Expanded(child: ConteudoMetronomo(controlador: _metronomo)),
            ],
          ),
        ),
      ),
    );
  }

  void _abrirAjustes(BuildContext context) {
    unawaited(
      abrirFolha(
        context,
        titulo: (textos) => textos.ajustes,
        conteudo: (_) => ConteudoAjustes(
          ajustes: widget.ajustes,
          controlador: _controlador,
          versao: widget.versao,
        ),
      ),
    );
  }
}

/// Topo: a marca, a chave Auto (só no afinador) e o botão de ajustes.
class _Topo extends StatelessWidget {
  const _Topo({
    required this.controlador,
    required this.mostrarAuto,
    required this.aoAbrirAjustes,
  });

  final ControladorAfinador controlador;
  final bool mostrarAuto;
  final VoidCallback aoAbrirAjustes;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 6, 2),
      child: Row(
        children: [
          ExcludeSemantics(
            child: CustomPaint(
              size: const Size(24, 26),
              painter: PintorPalheta(cor: cores.accent, corOnda: cores.fundo),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: familiaDisplay,
                    fontSize: 25,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.5,
                    height: 1,
                    color: cores.texto,
                  ),
                  // O nome é uma palavra só, "OpenTuner": as duas metades se
                  // distinguem pela cor e pelo peso. Não se traduz.
                  children: [
                    const TextSpan(text: 'Open'),
                    TextSpan(
                      text: 'Tuner',
                      style: TextStyle(
                        color: cores.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ),
          if (mostrarAuto)
            Semantics(
              toggled: controlador.auto,
              button: true,
              label: textos.autoDescricao,
              onTap: () => controlador.definirAuto(!controlador.auto),
              excludeSemantics: true,
              child: InkWell(
                key: const Key('auto'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => controlador.definirAuto(!controlador.auto),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          textos.auto,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.96,
                            color: cores.textoSecundario,
                          ),
                        ),
                        const SizedBox(width: 10),
                        TrilhoChave(ligada: controlador.auto),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          IconButton(
            key: const Key('abrir-ajustes'),
            tooltip: textos.ajustes,
            onPressed: aoAbrirAjustes,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: IconeAjustes(cor: cores.textoSecundario),
          ),
        ],
      ),
    );
  }
}

/// A escolha entre afinador e metrônomo: duas metades de uma pílula, a
/// escolhida em relevo. Cada metade tem 48 de altura para o toque.
class SeletorFerramenta extends StatelessWidget {
  const SeletorFerramenta({
    super.key,
    required this.ferramenta,
    required this.aoEscolher,
  });

  final Ferramenta ferramenta;
  final ValueChanged<Ferramenta> aoEscolher;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    Widget metade(Ferramenta f, String nome) {
      final escolhida = f == ferramenta;
      return Expanded(
        child: Semantics(
          button: true,
          selected: escolhida,
          excludeSemantics: true,
          label: nome,
          onTap: () => aoEscolher(f),
          child: GestureDetector(
            key: Key('ferramenta-${f.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => aoEscolher(f),
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: escolhida ? cores.superficie : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: escolhida
                        ? [
                            BoxShadow(
                              color: cores.texto.withValues(alpha: 0.12),
                              blurRadius: 2,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.3),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: escolhida ? FontWeight.w700 : FontWeight.w600,
                      color: escolhida ? cores.texto : cores.textoSecundario,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: textos.ferramenta,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: cores.superficieAlta,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: [
              metade(Ferramenta.afinador, textos.afinador),
              metade(Ferramenta.metronomo, textos.metronomo),
            ],
          ),
        ),
      ),
    );
  }
}

/// O gráfico em cima e a cabeça do instrumento embaixo, com o gráfico
/// encolhendo primeiro quando a tela é baixa.
class _AreaAfinador extends StatelessWidget {
  const _AreaAfinador({required this.controlador});

  final ControladorAfinador controlador;

  /// Altura mínima do gráfico antes de a cabeça começar a encolher.
  static const _graficoMinimo = 200.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, restricoes) {
        final largura = restricoes.maxWidth;
        final altura = restricoes.maxHeight;
        final escala = largura / 390;
        final cordas = controlador.afinacao.notas.length;

        // A cabeça quer 274 px no desenho de 390; cede até a escala em que
        // os botões ainda ficam a 48 dp um do outro, nunca abaixo dela.
        final cabecaMinima =
            GeometriaCabeca.alturaDesenho *
            GeometriaCabeca.escalaMinima(cordas);
        final cabecaIdeal = math.max(
          GeometriaCabeca.alturaDesenho * escala,
          cabecaMinima,
        );
        // O alto da cabeça é vazio: o gráfico entra 26 px nele.
        const entrada = 26 / GeometriaCabeca.alturaDesenho;
        final alturaCabeca = ((altura - _graficoMinimo) / (1 - entrada)).clamp(
          cabecaMinima,
          cabecaIdeal,
        );
        final sobreposicao = alturaCabeca * entrada;
        final alturaGrafico = math.max(
          0.0,
          altura - alturaCabeca + sobreposicao,
        );
        final geometria = GeometriaGrafico(Size(largura, alturaGrafico));

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: alturaGrafico,
              child: _Grafico(
                controlador: controlador,
                geometria: geometria,
                margemInferior: sobreposicao,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: alturaCabeca,
              child: CabecaInstrumento(controlador: controlador),
            ),
          ],
        );
      },
    );
  }
}

class _Grafico extends StatelessWidget {
  const _Grafico({
    required this.controlador,
    required this.geometria,
    required this.margemInferior,
  });

  final ControladorAfinador controlador;
  final GeometriaGrafico geometria;

  /// Faixa de baixo que a cabeça do instrumento cobre.
  final double margemInferior;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final permitido = controlador.permissao == EstadoPermissao.concedida;
    final pedir =
        controlador.permissao == EstadoPermissao.pendente ||
        controlador.permissao == EstadoPermissao.negadaDeVez;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: PintorGrade(
                corGrade: cores.gradeSutil,
                corLinha: cores.linha,
              ),
              foregroundPainter: PintorRastro(
                historico: controlador.historico,
                corAfinado: cores.afinado,
                corPerto: cores.perto,
                corLonge: cores.longe,
              ),
            ),
          ),
        ),
        // O rastro esmaece perto da cabeça do instrumento.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: geometria.alturaEsmaecer,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [cores.fundo.withValues(alpha: 0), cores.fundo],
                ),
              ),
            ),
          ),
        ),
        if (!pedir)
          Positioned.fill(child: MarcasBemolSustenido(geometria: geometria)),
        if (pedir)
          Positioned.fill(
            top: 8,
            bottom: margemInferior,
            child: PainelPermissao(controlador: controlador),
          )
        else ...[
          if (permitido)
            Positioned.fill(
              child: LinhaAfinada(
                leitura: controlador.leitura,
                geometria: geometria,
              ),
            ),
          if (permitido)
            Positioned.fill(
              child: NotaAlvo(controlador: controlador, geometria: geometria),
            ),
          Positioned.fill(
            child: RepaintBoundary(
              child: IndicadorDesvio(
                leitura: controlador.leitura,
                precisao: controlador.ajustes.precisao,
                geometria: geometria,
              ),
            ),
          ),
          _Anunciador(
            leitura: controlador.leitura,
            precisao: controlador.ajustes.precisao,
          ),
        ],
      ],
    );
  }
}

/// Anuncia pelo leitor de tela o estado da corda (frouxa, apertada, afinada)
/// só quando muda, e no máximo uma vez por segundo. A mudança que chega
/// dentro desse segundo não se perde: quando ele acaba, o estado de então é
/// conferido de novo (a exibição calma para de mudar com a corda parada, e
/// nenhum aviso chegaria depois). Sem instrução (dentro da tolerância, ainda
/// sem o ✓), nada é dito.
class _Anunciador extends StatefulWidget {
  const _Anunciador({required this.leitura, required this.precisao});

  final ValueListenable<LeituraTela> leitura;
  final Precisao precisao;

  @override
  State<_Anunciador> createState() => _AnunciadorState();
}

class _AnunciadorState extends State<_Anunciador> {
  static const _intervalo = Duration(seconds: 1);

  /// Ativo durante o segundo depois de uma fala; ao acabar, confere de novo.
  Timer? _espera;
  Direcao? _anunciada;

  @override
  void initState() {
    super.initState();
    widget.leitura.addListener(_aoMudar);
  }

  @override
  void didUpdateWidget(_Anunciador antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.leitura != widget.leitura) {
      antigo.leitura.removeListener(_aoMudar);
      widget.leitura.addListener(_aoMudar);
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    widget.leitura.removeListener(_aoMudar);
    super.dispose();
  }

  void _aoMudar() {
    if (!mounted || !MediaQuery.of(context).accessibleNavigation) return;
    if (_espera?.isActive ?? false) return;
    final direcao = direcaoDe(widget.leitura.value, widget.precisao);
    if (direcao == _anunciada) return;
    final textos = context.textos;
    final mensagem = switch (direcao) {
      Direcao.apertar => textos.aperteACorda,
      Direcao.afrouxar => textos.afrouxeACorda,
      Direcao.afinada => textos.afinada,
      Direcao.nenhuma || null => null,
    };
    if (mensagem == null) return;
    _anunciada = direcao;
    _espera = Timer(_intervalo, _aoMudar);
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        mensagem,
        Directionality.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Barra inferior: Instrumento e Afinação, e nada mais (RF-13).
class _BarraInferior extends StatelessWidget {
  const _BarraInferior({required this.controlador});

  final ControladorAfinador controlador;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cores.superficie,
        border: Border(top: BorderSide(color: cores.grade)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        // A largura de cada botão é medida aqui, por fora do IntrinsicHeight
        // (que não aceita LayoutBuilder dentro), para o nome decidir se cabe.
        child: LayoutBuilder(
          builder: (context, restricoes) {
            final larguraBotao = (restricoes.maxWidth - _espacoEntreBotoes) / 2;
            return _botoes(context, larguraBotao);
          },
        ),
      ),
    );
  }

  static const _espacoEntreBotoes = 10.0;

  Widget _botoes(BuildContext context, double larguraBotao) {
    final textos = context.textos;
    final instrumento = controlador.instrumento;
    final notacao = controlador.ajustes.notacao;
    // Os dois botões com a mesma altura, a do mais alto.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _BotaoBarra(
              key: const Key('botao-instrumento'),
              largura: larguraBotao,
              rotulo: textos.instrumento,
              valor: nomeInstrumento(textos, instrumento.id),
              detalhe: quantidadeDeCordas(textos, instrumento),
              aoTocar: () => abrirFolha(
                context,
                titulo: (textos) => textos.instrumento,
                conteudo: (_) => ListaInstrumentos(controlador: controlador),
              ),
            ),
          ),
          const SizedBox(width: _espacoEntreBotoes),
          Expanded(
            child: _BotaoBarra(
              key: const Key('botao-afinacao'),
              largura: larguraBotao,
              rotulo: textos.afinacao,
              valor: nomeAfinacao(textos, controlador.afinacao.id),
              detalhe: notasDaAfinacao(textos, controlador.afinacao, notacao),
              aoTocar: () => abrirFolha(
                context,
                titulo: (textos) => textos.afinacao,
                subtitulo: (textos) => nomeInstrumento(textos, instrumento.id),
                conteudo: (_) => ListaAfinacoes(controlador: controlador),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botão grande da barra: rótulo pequeno, valor e detalhe, e a seta.
class _BotaoBarra extends StatelessWidget {
  const _BotaoBarra({
    super.key,
    required this.largura,
    required this.rotulo,
    required this.valor,
    required this.detalhe,
    required this.aoTocar,
  });

  /// Largura do botão inteiro, medida pela barra.
  final double largura;

  // Medidas internas do botão: o que sobra para o texto é a largura menos
  // os recuos e a seta.
  static const _recuoEsquerdo = 14.0;
  static const _recuoDireito = 8.0;
  static const _espacoSeta = 4.0;
  static const _tamanhoSeta = 24.0;

  /// O nome encolhe até 85% do tamanho para caber numa linha; menos que isso
  /// anularia o tamanho de texto pedido na acessibilidade, e ele quebra em
  /// duas linhas no lugar.
  static const _menorEscalaDoValor = 0.85;

  Widget _valor(BuildContext context, CoresOpenTuner cores) {
    final estilo = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w800,
      color: cores.texto,
    );
    final disponivel =
        largura - _recuoEsquerdo - _recuoDireito - _espacoSeta - _tamanhoSeta;
    final pintor = TextPainter(
      text: TextSpan(text: valor, style: estilo),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final necessario = pintor.width;
    pintor.dispose();
    if (necessario <= disponivel) {
      return Text(valor, maxLines: 1, style: estilo);
    }
    if (necessario * _menorEscalaDoValor <= disponivel) {
      // Encolhe um pouco para caber numa linha ("Violão / Guitarra").
      return Text(
        valor,
        maxLines: 1,
        style: estilo.copyWith(fontSize: 16 * disponivel / necessario),
      );
    }
    return Text(
      valor,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: estilo,
    );
  }

  final String rotulo;
  final String valor;
  final String detalhe;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Material(
      color: cores.superficieAlta,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            _recuoEsquerdo,
            8,
            _recuoDireito,
            8,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      rotulo.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.88,
                        color: cores.textoSecundario,
                      ),
                    ),
                    const SizedBox(height: 1),
                    _valor(context, cores),
                    Text(
                      detalhe,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: cores.textoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: _espacoSeta),
              Icon(
                Icons.keyboard_arrow_up_rounded,
                size: _tamanhoSeta,
                color: cores.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
