import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Título miúdo e linhas divididas: os grupos da lista por horário e das
/// folhas de categorias.
class PosterCategoryGroup extends StatelessWidget {
  const PosterCategoryGroup({super.key, required this.rows, this.title});

  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null) PosterCategoryGroupTitle(title),
        for (final (index, row) in rows.indexed) ...[
          if (index > 0)
            Divider(
              height: 1,
              thickness: 1,
              indent: AppSpacing.screenH,
              endIndent: AppSpacing.screenH,
              color: AppBorders.baseSide(context.themeColors).color,
            ),
          row,
        ],
      ],
    );
  }
}

class PosterCategoryGroupTitle extends StatelessWidget {
  const PosterCategoryGroupTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.screenH,
      12,
      AppSpacing.screenH,
      4,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppTypography.soraRegular(
          fontSize: 14,
          color: context.themeColors.onSurfaceMuted,
          height: 20 / 14,
        ),
      ),
    ),
  );
}

/// Corpo de uma linha: nome e segunda linha à esquerda, [trailing] à direita.
class PosterCategoryRowFrame extends StatelessWidget {
  const PosterCategoryRowFrame({
    super.key,
    required this.name,
    required this.detail,
    this.trailing,
    required this.end,
    this.dimmed = false,
    this.minHeight = 60,
  });

  /// Preço ou hora nunca tomam o lugar do nome.
  static const double _maxTrailingWidth = 128;

  final String name;

  /// Segunda linha; sem texto, some.
  final TextSpan detail;
  final Widget? trailing;

  /// Círculo ou seta: o que o toque faz.
  final Widget end;
  final bool dimmed;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final trailing = this.trailing;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenH,
          vertical: 8,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 16,
                      color: dimmed ? colors.onSurfaceMuted : colors.onSurface,
                      letterSpacing: -0.2,
                      height: 20 / 16,
                    ),
                  ),
                  if (detail.toPlainText().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text.rich(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: colors.onSurfaceMuted,
                        height: 16 / 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxTrailingWidth),
                child: trailing,
              ),
            ],
            const SizedBox(width: 12),
            SizedBox(width: 24, child: Center(child: end)),
          ],
        ),
      ),
    );
  }
}

/// Valor em destaque e o apoio embaixo, encostados à direita.
class PosterCategoryFigure extends StatelessWidget {
  const PosterCategoryFigure({
    super.key,
    required this.value,
    required this.valueStyle,
    required this.caption,
    required this.captionColor,
    this.captionWeight = FontWeight.w600,
  });

  final String value;
  final TextStyle valueStyle;
  final String caption;
  final Color captionColor;
  final FontWeight captionWeight;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    mainAxisSize: MainAxisSize.min,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, maxLines: 1, style: valueStyle),
      ),
      if (caption.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          caption,
          maxLines: 2,
          textAlign: TextAlign.end,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 12,
            fontWeight: captionWeight,
            color: captionColor,
            height: 16 / 12,
          ),
        ),
      ],
    ],
  );
}
