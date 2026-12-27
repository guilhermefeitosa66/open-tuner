import 'package:flutter/material.dart';

import '../../app/tema.dart';

/// Controle segmentado do protótipo: a opção escolhida em madeira.
class Segmentos<T> extends StatelessWidget {
  const Segmentos({
    super.key,
    required this.chave,
    required this.valor,
    required this.opcoes,
    required this.aoEscolher,
  });

  final String chave;
  final T valor;
  final Map<T, String> opcoes;
  final ValueChanged<T> aoEscolher;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cores.superficieAlta,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          for (final MapEntry(key: opcao, value: rotulo) in opcoes.entries)
            Expanded(
              child: Semantics(
                selected: opcao == valor,
                button: true,
                inMutuallyExclusiveGroup: true,
                child: Material(
                  color: opcao == valor ? cores.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    key: Key('$chave-${opcao is Enum ? opcao.name : opcao}'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => aoEscolher(opcao),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          child: Text(
                            rotulo,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: opcao == valor
                                  ? cores.sobreAccent
                                  : cores.texto,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
