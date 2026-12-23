import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_format.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_category_schedule.dart';
import '../discovery_spotlight/spotlight_list_status_pill.dart';
import 'poster_atoms.dart';
import 'poster_category_group.dart';
import 'poster_category_marks.dart';

/// "Intermediário Masculino, você joga aqui, Grupos, 11:00, em 20 min".
String posterScheduleRowLabel(PosterScheduleRow row) => [
  row.category.name,
  row.mineLabel,
  row.detail,
  row.time,
  row.wait,
  row.badge,
].whereType<String>().where((part) => part.isNotEmpty).join(', ');

/// Uma categoria na lista por horário: a hora ou o "ao vivo" à direita. O
/// toque abre a categoria.
class PosterScheduleTile extends StatelessWidget {
  const PosterScheduleTile({super.key, required this.row, required this.onTap});

  final PosterScheduleRow row;
  final VoidCallback onTap;

  Widget? _trailing(BuildContext context) {
    final colors = context.themeColors;
    if (row.badge case final badge?) {
      return row.isLive
          ? _LiveBadge(badge)
          : PosterToneChip(label: badge, tone: SpotlightTone.muted);
    }
    final time = row.time;
    if (time == null) return null;
    return PosterCategoryFigure(
      value: time,
      valueStyle: AppTypography.mono(
        fontSize: 16,
        color: colors.onSurface,
        height: 20 / 16,
      ),
      caption: row.wait ?? '',
      captionColor: colors.onSurfaceMuted,
      captionWeight: FontWeight.w400,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Só na folha e depois do evento: na seção a dele fica no destaque.
    final mineLabel = row.mineLabel;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: posterScheduleRowLabel(row),
      child: PosterCategoryRowFrame(
        name: row.category.name,
        minHeight: 64,
        detail: mineLabel != null
            ? TextSpan(
                children: [
                  TextSpan(
                    text: mineLabel,
                    style: TextStyle(
                      color: context.themeColors.brandText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (row.detail.isNotEmpty) TextSpan(text: ' · ${row.detail}'),
                ],
              )
            : TextSpan(text: row.detail),
        trailing: _trailing(context),
        end: const PosterRowChevron(),
      ),
    );
  }
}

class PosterRowChevron extends StatelessWidget {
  const PosterRowChevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    Icons.chevron_right_rounded,
    size: 22,
    color: context.themeColors.onSurfaceMuted,
  );
}

/// "2 ao vivo" com o fundo da tela por baixo: sobre a folha ou a superfície de
/// destaque o vermelho translúcido sozinho não chega a 4,5:1.
class _LiveBadge extends StatelessWidget {
  const _LiveBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.themeColors.canvas,
      borderRadius: AppRadii.pillAll,
    ),
    child: SpotlightListStatusPill(label: label, tone: SpotlightTone.live),
  );
}

/// A categoria do atleta dentro da superfície de destaque.
class PosterMyScheduleTile extends StatelessWidget {
  const PosterMyScheduleTile({
    super.key,
    required this.row,
    required this.onTap,
  });

  final PosterScheduleRow row;
  final VoidCallback onTap;

  /// "Grupos · 11:00, em 20 min".
  String get _detail => joinSpotlightParts([
    row.detail,
    [row.time, row.wait].whereType<String>().join(', '),
  ]);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final badge = row.badge;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: posterScheduleRowLabel(row),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (row.mineLabel case final label?)
                        PosterToneChip(label: label, tone: SpotlightTone.brand),
                      if (badge != null)
                        row.isLive
                            ? _LiveBadge(badge)
                            : PosterToneChip(
                                label: badge,
                                tone: SpotlightTone.muted,
                              ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    row.category.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                      letterSpacing: -0.4,
                      height: 24 / 18,
                    ),
                  ),
                  if (_detail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      _detail,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: colors.onSurfaceMuted,
                        height: 20 / 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            const PosterRowChevron(),
          ],
        ),
      ),
    );
  }
}
