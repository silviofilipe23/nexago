import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/ladder.dart';
import '../../domain/ladder_labels.dart';
import '../../domain/ladder_ranking.dart';
import 'ladder_ui.dart';

/// Chips de escolha (divisão ou categoria). `null` no valor = "Todas".
class LadderChoiceChips<T> extends StatelessWidget {
  const LadderChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final option in options) ...[
            ChoiceChip(
              label: Text(labelOf(option)),
              selected: option == selected,
              showCheckmark: false,
              onSelected: (_) => onSelected(option),
              labelStyle: AppTypography.labelL.copyWith(
                color: option == selected ? colors.white : colors.onSurface,
              ),
              selectedColor: colors.brand,
              backgroundColor: colors.surfaceRaised,
              side: BorderSide.none,
              shape: const StadiumBorder(),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

/// A lista da divisão: posição, atleta, categoria, grupo da rodada e o
/// movimento da última rodada fechada. O atleta logado vem destacado.
class LadderRankingList extends StatelessWidget {
  const LadderRankingList({
    super.key,
    required this.entries,
    required this.groupByUid,
    required this.uid,
  });

  final List<LadderEntry> entries;
  final Map<String, int> groupByUid;
  final String uid;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: LadderNote('Ninguém nesta categoria.'),
      );
    }
    return Column(
      children: [
        for (final e in entries)
          _RankingRow(
            entry: e,
            group: groupByUid[e.id],
            isMe: e.id == uid,
          ),
      ],
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow(
      {required this.entry, required this.group, required this.isMe});

  final LadderEntry entry;
  final int? group;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final move = lastMoveLabel(entry);
    final last = entry.lastRound;
    final meta = [
      if (entry.category.isNotEmpty) 'Cat. ${entry.category}',
      if (group != null) 'Grupo $group',
      if (entry.status == LadderEntryStatus.invited) 'convidado',
      if (entry.position == null && entry.status == LadderEntryStatus.active)
        'entra no próximo fechamento',
    ].join(' · ');
    return Container(
      key: Key('ladder-rank-${entry.id}'),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isMe ? colors.brand.withValues(alpha: 0.12) : null,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(
              entry.position == null ? '–' : '${entry.position}º',
              style: AppTypography.monoStat.copyWith(
                fontSize: 14,
                color: isMe ? colors.brandText : colors.onSurface,
              ),
            ),
          ),
          LadderAvatar(name: entry.name, photoUrl: entry.photoUrl, size: 32),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '${entry.name} (você)' : entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleS.copyWith(color: colors.onSurface),
                ),
                if (meta.isNotEmpty)
                  Text(
                    meta,
                    style: AppTypography.bodyS
                        .copyWith(color: colors.onSurfaceMuted),
                  ),
              ],
            ),
          ),
          if (move != null)
            LadderMovePill(label: move, delta: last?.delta ?? 0),
        ],
      ),
    );
  }
}

/// Opções do filtro de categoria: `null` (todas) e as da divisão.
List<String?> categoryOptions(LadderDivision? division) =>
    [null, ...?division?.categories];

String categoryOptionLabel(String? category) =>
    category == null ? 'Todas' : 'Cat. $category';

/// Lista já filtrada, pronta para a seção.
List<LadderEntry> filteredRanking(
        List<LadderEntry> entries, String? category) =>
    divisionRanking(entries, category: category);
