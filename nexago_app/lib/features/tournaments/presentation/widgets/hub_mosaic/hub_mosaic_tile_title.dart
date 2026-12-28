import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

/// Cabeçalho da peça: ícone de 16 + nome em 13/700, na cor do acento. O nome
/// do destino aparece sempre inteiro (ver `build`).
///
/// CONTRATO: toda peça usa este cabeçalho no canto superior esquerdo
/// (`HubMosaicMetrics.tilePadH`, `tilePadTop`), com o canto direito livre
/// para o "⋯".
class HubMosaicTileTitle extends StatelessWidget {
  const HubMosaicTileTitle({
    super.key,
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.textColor,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final Color iconColor;
  final Color textColor;

  /// Selo ao lado do nome (ex.: NOVO).
  final Widget? trailing;

  static const double _iconSize = 16;
  static const double _iconGap = 6;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    final style = AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: textColor,
      letterSpacing: -0.2,
      height: 18 / 13,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final showIcon =
            _nameFitsWithIcon(context, style, constraints.maxWidth);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showIcon) ...[
              Icon(icon, size: _iconSize, color: iconColor),
              const SizedBox(width: _iconGap),
            ],
            // O nome do destino nunca corta: sem espaço, sai o ícone; ainda
            // sem espaço (peça estreita com letra grande), a letra encolhe.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label, maxLines: 1, softWrap: false, style: style),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 6), trailing],
          ],
        );
      },
    );
  }

  /// Com selo ao lado ([trailing]) o nome é curto e o ícone fica.
  bool _nameFitsWithIcon(
    BuildContext context,
    TextStyle style,
    double maxWidth,
  ) {
    if (!maxWidth.isFinite || trailing != null) return true;
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final nameWidth = painter.width;
    painter.dispose();
    return nameWidth + _iconSize + _iconGap <= maxWidth;
  }
}
