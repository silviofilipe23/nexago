import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'ranking_avatar.dart';
import 'ranking_palette.dart';
import 'ranking_sheet_frame.dart';

/// Quem está logo acima e logo abaixo de quem olha.
class RankingPersonNeighbors extends StatelessWidget {
  const RankingPersonNeighbors({
    super.key,
    required this.neighbors,
    this.onOpenPerson,
  });

  final List<PredictionNeighbor> neighbors;

  /// Nulo deixa os vizinhos só para leitura, sem seta.
  final ValueChanged<String>? onOpenPerson;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final neighbor in neighbors)
        _Neighbor(neighbor: neighbor, onOpenPerson: onOpenPerson),
    ],
  );
}

class _Neighbor extends StatelessWidget {
  const _Neighbor({required this.neighbor, required this.onOpenPerson});

  static const double _avatarSize = 44;
  static const double _chevronSize = 22;

  final PredictionNeighbor neighbor;
  final ValueChanged<String>? onOpenPerson;

  String get _semanticLabel => '${neighbor.title}. ${neighbor.detail}';

  @override
  Widget build(BuildContext context) {
    final onOpenPerson = this.onOpenPerson;
    if (onOpenPerson == null) {
      return Semantics(
        container: true,
        label: _semanticLabel,
        excludeSemantics: true,
        child: _line(showChevron: false),
      );
    }
    return Semantics(
      container: true,
      child: PosterPressable(
        semanticLabel: _semanticLabel,
        onTap: () => closeRankingSheet(
          context,
          then: () => onOpenPerson(neighbor.person.userId),
        ),
        child: _line(showChevron: true),
      ),
    );
  }

  Widget _line({required bool showChevron}) => Container(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: RankingPalette.hairline)),
    ),
    child: Row(
      spacing: AppSpacing.md,
      children: [
        RankingAvatar(person: neighbor.person, size: _avatarSize),
        Expanded(child: _texts()),
        if (showChevron)
          const Icon(
            Icons.chevron_right_rounded,
            size: _chevronSize,
            color: RankingPalette.mutedInk,
          ),
      ],
    ),
  );

  Widget _texts() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        neighbor.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: RankingPalette.ink,
          height: 20 / 15,
          letterSpacing: -0.3,
        ),
      ),
      RankingSheetNote(neighbor.detail),
    ],
  );
}
