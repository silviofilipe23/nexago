import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_rank_text.dart';

/// O miolo da linha aberta: uma célula por etapa, o resumo e o perfil.
class SeasonRankCampaign extends StatelessWidget {
  const SeasonRankCampaign({
    super.key,
    required this.row,
    required this.onOpenStage,
    required this.onOpenProfile,
  });

  static const _fadeDuration = Duration(milliseconds: 180);

  final LeagueSeasonRow row;
  final ValueChanged<int> onOpenStage;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (row.campaign.isNotEmpty)
            _CampaignGrid(row: row, onOpenStage: onOpenStage),
          if (row.summary.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                row.summary,
                style: seasonRankText(
                  13,
                  20,
                  FontWeight.w400,
                  posterSecondary(context),
                ),
              ),
            ),
          const SizedBox(height: 12),
          _ProfileButton(label: row.profileLabel, onTap: onOpenProfile),
        ],
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return content;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _fadeDuration,
      curve: Curves.easeOut,
      builder: (_, value, child) => Opacity(opacity: value, child: child),
      child: content,
    );
  }
}

/// As células numa linha só; quando não cabem com 44 de largura cada, em
/// linhas do mesmo tamanho.
class _CampaignGrid extends StatelessWidget {
  const _CampaignGrid({required this.row, required this.onOpenStage});

  static const double _gap = 4;
  static const double _minCellWidth = 46;

  final LeagueSeasonRow row;
  final ValueChanged<int> onOpenStage;

  @override
  Widget build(BuildContext context) {
    final cells = row.campaign;
    final textScale = MediaQuery.textScalerOf(context).scale(11) / 11;
    final minWidth = _minCellWidth * math.max(1.0, textScale);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = ((constraints.maxWidth + _gap) / (minWidth + _gap)).floor();
        final lines = (cells.length / math.max(1, fit)).ceil();
        final perLine = (cells.length / lines).ceil();
        return Column(
          children: [
            for (var line = 0; line < lines; line++)
              Padding(
                padding: EdgeInsets.only(top: line == 0 ? 0 : _gap),
                child: Row(
                  children: [
                    for (
                      var i = line * perLine;
                      i < (line + 1) * perLine;
                      i++
                    ) ...[
                      if (i > line * perLine) const SizedBox(width: _gap),
                      Expanded(
                        child: i < cells.length
                            ? _CampaignCell(
                                cell: cells[i],
                                isViewer: row.isViewer,
                                onTap: () => onOpenStage(cells[i].pageIndex),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CampaignCell extends StatelessWidget {
  const _CampaignCell({
    required this.cell,
    required this.isViewer,
    required this.onTap,
  });

  static const double _minHeight = 72;

  final LeagueSeasonCampaignCell cell;
  final bool isViewer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final counts = cell.kind == LeagueSeasonResultKind.counted;
    final ink = counts
        ? colors.onSurface
        : isViewer
        ? posterSecondary(context)
        : colors.onSurfaceMuted;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: cell.semanticLabel,
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        decoration: BoxDecoration(
          color: counts ? colors.onSurface.withValues(alpha: 0.12) : null,
          border: Border.all(
            color: counts
                ? Colors.transparent
                : colors.onSurface.withValues(alpha: 0.16),
          ),
          borderRadius: AppRadii.mdAll,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _line(cell.caption, 11, FontWeight.w500, 16, ink),
            _line(cell.placeLabel, 16, FontWeight.w800, 20, ink),
            _line(
              cell.pointsLabel,
              11,
              FontWeight.w600,
              16,
              ink,
              isStruck: cell.kind == LeagueSeasonResultKind.discarded,
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(
    String text,
    double size,
    FontWeight weight,
    double lineHeight,
    Color ink, {
    bool isStruck = false,
  }) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      style:
          seasonRankText(
            size,
            lineHeight,
            weight,
            ink,
            letterSpacing: size > 11 ? -0.4 : 0,
          ).copyWith(
            decoration: isStruck ? TextDecoration.lineThrough : null,
            decorationColor: ink,
          ),
    ),
  );
}

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: 0.10),
          borderRadius: AppRadii.pillAll,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: seasonRankText(13, 20, FontWeight.w700, colors.onSurface),
        ),
      ),
    );
  }
}
