import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_category_groups.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'poster_atoms.dart';
import 'poster_category_group.dart';
import 'poster_category_marks.dart';
import 'poster_schedule_tile.dart';

/// Uma categoria na folha de escolha. O fim da linha diz o que o toque faz:
/// círculo marca, seta abre os detalhes.
class PosterPickTile extends StatelessWidget {
  const PosterPickTile({
    super.key,
    required this.category,
    required this.onTap,
  });

  final PosterCategory category;
  final VoidCallback onTap;

  String _semanticLabel(PosterPickDetail detail) => [
    category.name,
    if (category.chipLabel case final chip?) chip,
    detail.text,
    '${category.priceLabel} ${category.priceCaption}'.trim(),
    category.spotsLabel,
    if (!category.selectable)
      'Ver detalhes'
    else if (category.selected)
      'Marcada. Toque para desmarcar'
    else
      'Desmarcada. Toque para escolher',
  ].where((part) => part.isNotEmpty).join(', ');

  /// Verde e amarelo só onde a vaga ainda serve a ele.
  Color _spotsColor(BuildContext context) => spotlightToneColor(
    context,
    category.selectable && category.total > 0
        ? category.spotsTone
        : SpotlightTone.muted,
  );

  Color _highlightColor(BuildContext context, SpotlightTone tone) =>
      tone == SpotlightTone.muted
      ? posterSecondary(context)
      : spotlightToneColor(context, tone);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final detail = posterPickDetailOf(category);
    final highlight = detail.highlight;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: _semanticLabel(detail),
      selected: category.selectable ? category.selected : null,
      child: PosterCategoryRowFrame(
        name: category.name,
        dimmed: category.isDimmed,
        detail: highlight == null
            ? TextSpan(text: detail.text)
            : TextSpan(
                children: [
                  TextSpan(
                    text: highlight,
                    style: TextStyle(
                      color: _highlightColor(context, detail.highlightTone),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detail.text.isNotEmpty)
                    TextSpan(text: ' · ${detail.text}'),
                ],
              ),
        trailing: PosterCategoryFigure(
          value: category.priceLabel,
          valueStyle: AppTypography.soraRegular(
            fontSize: 16,
            color: category.isDimmed ? colors.onSurfaceMuted : colors.onSurface,
            height: 20 / 16,
          ),
          caption: category.spotsShortLabel,
          captionColor: _spotsColor(context),
        ),
        end: category.selectable
            ? PosterPickMark(selected: category.selected, size: 24)
            : const PosterRowChevron(),
      ),
    );
  }
}
