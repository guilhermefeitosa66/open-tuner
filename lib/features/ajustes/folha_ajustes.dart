import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/idioma.dart';
import '../../app/tema.dart';
import '../../dados/ajustes.dart';
import '../../dados/preferencias.dart';
import '../afinador/controlador_afinador.dart';
import '../afinador/desenhos.dart';
import '../sobre/tela_sobre.dart';
import 'ajustes_escuta.dart';
import 'segmentos.dart';

/// Conteúdo da folha de ajustes (RF-17): tema, idioma, nome das notas,
/// tolerância, sensibilidade do microfone, referência do Lá e tela ligada.
class ConteudoAjustes extends StatelessWidget {
  const ConteudoAjustes({
    super.key,
    required this.ajustes,
    required this.controlador,
    required this.versao,
  });

  final Ajustes ajustes;

  /// O afinador atrás da folha: a prévia e o medidor mostram o que ele ouve.
  final ControladorAfinador controlador;
  final String versao;

  @override
  Widget build(BuildContext context) {
    final textos = context.textos;
    final cores = context.cores;
    return ListenableBuilder(
      listenable: ajustes,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Secao(
              titulo: textos.tema,
              child: Segmentos<TemaEscolhido>(
                chave: 'tema',
                valor: ajustes.tema,
                opcoes: {
                  TemaEscolhido.sistema: textos.temaSistema,
                  TemaEscolhido.claro: textos.temaClaro,
                  TemaEscolhido.escuro: textos.temaEscuro,
                },
                aoEscolher: (valor) => ajustes.tema = valor,
              ),
            ),
            const SizedBox(height: 18),
            _Secao(
              titulo: textos.idioma,
              child: _SeletorIdioma(ajustes: ajustes),
            ),
            const SizedBox(height: 18),
            _Secao(
              titulo: textos.nomeDasNotas,
              child: Segmentos<Notacao>(
                chave: 'notacao',
                valor: ajustes.notacao,
                opcoes: {
                  Notacao.letras: textos.notasLetras,
                  Notacao.solfejo: textos.notasSolfejo,
                },
                aoEscolher: (valor) => ajustes.notacao = valor,
              ),
            ),
            const SizedBox(height: 18),
            AjustesEscuta(ajustes: ajustes, controlador: controlador),
            const SizedBox(height: 18),
            _ReferenciaLa(ajustes: ajustes),
            const SizedBox(height: 14),
            _TelaLigada(ajustes: ajustes),
            const SizedBox(height: 14),
            Text(
              textos.sobre(versao),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: cores.textoSecundario),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton.icon(
                key: const Key('abrir-sobre'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TelaSobre(versao: versao),
                  ),
                ),
                icon: Icon(Icons.info_outline, color: cores.accent),
                label: Text(
                  textos.sobreTitulo,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: cores.accent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Secao extends StatelessWidget {
  const _Secao({required this.titulo, required this.child});

  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            titulo,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: context.cores.texto,
            ),
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

/// O seletor de idioma: o do aparelho ou um dos idiomas do app, com a
/// bandeira e o nome na própria língua.
class _SeletorIdioma extends StatelessWidget {
  const _SeletorIdioma({required this.ajustes});

  final Ajustes ajustes;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    final estilo = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: cores.texto,
    );

    Widget opcao(OpcaoIdioma opcao) => Row(
      children: [
        ExcludeSemantics(
          child: Text(opcao.bandeira, style: const TextStyle(fontSize: 20)),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            nomeIdioma(textos, opcao.codigo),
            style: estilo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: cores.superficieAlta,
        borderRadius: BorderRadius.circular(13),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          key: const Key('idioma'),
          value: ajustes.idioma,
          isExpanded: true,
          itemHeight: 52,
          borderRadius: BorderRadius.circular(13),
          dropdownColor: cores.superficie,
          iconEnabledColor: cores.accent,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          items: [
            for (final item in opcoesIdioma)
              DropdownMenuItem<String?>(
                key: Key('idioma-${item.codigo ?? 'sistema'}'),
                value: item.codigo,
                child: opcao(item),
              ),
          ],
          onChanged: (codigo) => ajustes.idioma = codigo,
        ),
      ),
    );
  }
}

class _ReferenciaLa extends StatelessWidget {
  const _ReferenciaLa({required this.ajustes});

  final Ajustes ajustes;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    final idioma = Localizations.localeOf(context).toLanguageTag();
    final valor = textos.frequenciaHz(
      NumberFormat('0', idioma).format(ajustes.a4),
    );

    Widget botao(String simbolo, String rotulo, int passo, bool ativo) =>
        Semantics(
          button: true,
          enabled: ativo,
          label: rotulo,
          onTap: ativo ? () => ajustes.a4 = ajustes.a4 + passo : null,
          excludeSemantics: true,
          child: Material(
            color: cores.superficieAlta,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: Key('a4-$passo'),
              borderRadius: BorderRadius.circular(12),
              onTap: ativo ? () => ajustes.a4 = ajustes.a4 + passo : null,
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: Text(
                    simbolo,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: ativo
                          ? cores.texto
                          : cores.textoSecundario.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                textos.referenciaLa,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: cores.texto,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                textos.referenciaLaDescricao,
                style: TextStyle(fontSize: 13, color: cores.textoSecundario),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        botao('−', textos.diminuirReferencia, -1, ajustes.a4 > a4Minimo),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 76),
          child: Semantics(
            liveRegion: true,
            child: Text(
              valor,
              key: const Key('a4-valor'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: cores.texto,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        botao('+', textos.aumentarReferencia, 1, ajustes.a4 < a4Maximo),
      ],
    );
  }
}

class _TelaLigada extends StatelessWidget {
  const _TelaLigada({required this.ajustes});

  final Ajustes ajustes;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final textos = context.textos;
    return Semantics(
      toggled: ajustes.telaLigada,
      button: true,
      child: InkWell(
        key: const Key('tela-ligada'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => ajustes.telaLigada = !ajustes.telaLigada,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      textos.manterTelaLigada,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cores.texto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      textos.manterTelaLigadaDescricao,
                      style: TextStyle(
                        fontSize: 13,
                        color: cores.textoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              TrilhoChave(ligada: ajustes.telaLigada),
            ],
          ),
        ),
      ),
    );
  }
}
