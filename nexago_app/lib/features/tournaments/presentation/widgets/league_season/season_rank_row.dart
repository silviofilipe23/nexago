import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_rank_bars.dart';
import 'season_rank_campaign.dart';
import 'season_rank_colors.dart';
import 'season_rank_text.dart';

/// Uma linha do ranking; aberta, mostra a campanha no lugar.
class SeasonRankRow extends StatefulWidget {
  const SeasonRankRow({
    super.key,
    required this.row,
    required this.isOpen,
    required this.onToggle,
    required this.onOpenProfile,
    required this.onOpenStage,
    this.onOpened,
  });

  final LeagueSeasonRow row;
  final bool isOpen;
  final VoidCallback onToggle;
  final VoidCallback onOpenProfile;
  final ValueChanged<int> onOpenStage;

  /// A linha acabou de abrir e já tem o tamanho novo: a lista rola até ela
  /// caber inteira.
  final ValueChanged<BuildContext>? onOpened;

  @override
  State<SeasonRankRow> createState() => _SeasonRankRowState();
}

class _SeasonRankRowState extends State<SeasonRankRow> {
  /// Respiro em volta da linha de quem olha, para separar das que passam por
  /// baixo quando ela está presa.
  static const double _haloWidth = 4;

  @override
  void didUpdateWidget(SeasonRankRow old) {
    super.didUpdateWidget(old);
    if (!widget.isOpen || old.isOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onOpened?.call(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final row = widget.row;
    final isOpen = widget.isOpen;
    final fill = row.isViewer
        ? seasonRankSelectedFill(colors)
        : isOpen
        ? seasonRankOpenFill(colors)
        : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppRadii.lgAll,
        boxShadow: [
          if (row.isViewer && !isOpen)
            BoxShadow(color: colors.surfaceSheet, spreadRadius: _haloWidth),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: isOpen,
            label: row.semanticLabel,
            hint: isOpen ? 'Fechar campanha' : 'Ver campanha',
            onTap: widget.onToggle,
            excludeSemantics: true,
            child: PosterPressable(
              onTap: widget.onToggle,
              child: _ClosedRow(row: row),
            ),
          ),
          if (isOpen)
            SeasonRankCampaign(
              row: row,
              onOpenStage: widget.onOpenStage,
              onOpenProfile: widget.onOpenProfile,
            ),
        ],
      ),
    );
  }
}

class _ClosedRow extends StatelessWidget {
  const _ClosedRow({required this.row});

  static const double _minHeight = 56;
  static const double _rankWidth = 40;
  static const double _pointsWidth = 76;

  final LeagueSeasonRow row;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final isFaded = row.isOutsideCut && !row.isViewer;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: _rankWidth),
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  row.rankLabel,
                  maxLines: 1,
                  style: seasonRankText(
                    18,
                    24,
                    FontWeight.w800,
                    isFaded ? colors.onSurfaceMuted : colors.onSurface,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
            ),
            Expanded(child: _RowNames(row: row)),
            const SizedBox(width: 8),
            SeasonRankBars(bars: row.bars, isViewer: row.isViewer),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: _pointsWidth),
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _RowPoints(label: row.pointsLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Um nome por linha, inteiro. No ranking por atleta a segunda linha é apoio
/// ("com Marina Prado").
class _RowNames extends StatelessWidget {
  const _RowNames({required this.row});

  final LeagueSeasonRow row;

  @override
  Widget build(BuildContext context) {
    final isAthlete = row.profileKind == LeagueSeasonProfileKind.athlete;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, name) in row.nameLines.indexed)
          Text(
            name,
            style: seasonRankText(
              13,
              18,
              isAthlete && index > 0 ? FontWeight.w500 : FontWeight.w700,
              isAthlete && index > 0
                  ? posterSecondary(context)
                  : context.themeColors.onSurface,
            ),
          ),
      ],
    );
  }
}

class _RowPoints extends StatelessWidget {
  const _RowPoints({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: label,
      style: seasonRankText(
        16,
        20,
        FontWeight.w800,
        context.themeColors.onSurface,
        letterSpacing: -0.4,
      ),
      children: [
        TextSpan(
          text: '\u00A0pts',
          style: seasonRankText(
            11,
            11,
            FontWeight.w500,
            posterSecondary(context),
          ),
        ),
      ],
    ),
    maxLines: 1,
    softWrap: false,
    textAlign: TextAlign.right,
  );
}
