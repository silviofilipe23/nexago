import 'package:flutter/material.dart';

import '../theme/app_theme_colors.dart';
import 'nexa_breakpoints.dart';

/// Lista e detalhe lado a lado quando há espaço (tablet deitado, iPad 13"):
/// a lista fica à esquerda com [listWidth] e o detalhe ocupa o resto.
///
/// Em espaço menor que [NexaListDetailLayout.minTwoPaneWidth] mostra só a
/// [list], e a tela continua abrindo o detalhe por cima, como no celular. A
/// decisão é pelo espaço da própria tela (já descontada a barra lateral).
class NexaListDetailLayout extends StatelessWidget {
  const NexaListDetailLayout({
    super.key,
    required this.list,
    required this.detail,
    this.listWidth = defaultListWidth,
  });

  final Widget list;

  /// O item aberto, ou um aviso de "escolha um item" quando não há nenhum.
  final Widget detail;
  final double listWidth;

  static const double defaultListWidth = 380;

  /// A partir daqui cabem lista e detalhe sem nenhum dos dois apertar.
  static const double minTwoPaneWidth = NexaBreakpoints.expanded;

  /// A tela com [width] de largura mostra os dois painéis.
  static bool showsTwoPanes(double width) => width >= minTwoPaneWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!showsTwoPanes(constraints.maxWidth)) return list;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: listWidth, child: list),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: context.themeColors.outline.withValues(alpha: 0.18),
            ),
            Expanded(child: detail),
          ],
        );
      },
    );
  }
}

/// Painel de detalhe vazio: nada escolhido ainda na lista.
class NexaDetailPlaceholder extends StatelessWidget {
  const NexaDetailPlaceholder({
    super.key,
    required this.icon,
    required this.message,
  });

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ColoredBox(
      color: colors.canvas,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: colors.onSurfaceMuted),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceMuted, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
