import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';

import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_round_scores.dart';
import '../../../domain/kob/kob_words.dart';
import 'kob_table_card.dart';

const _placeWidth = 28.0;
const _statWidth = 58.0;

/// A fase inteira numa lista só, na ordem da vaga: é onde se vê a disputa
/// entre atletas de grupos diferentes.
class KobOverallCard extends StatelessWidget {
  const KobOverallCard({
    super.key,
    required this.title,
    required this.rows,
    required this.athletes,
    required this.words,
  });

  final String title;
  final List<KobOverallRow> rows;
  final KobAthletes athletes;
  final KobWords words;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final cutAfter = rows.where((row) => row.qualifying).length;
    final header = AppTypography.eyebrow.copyWith(color: colors.onSurfaceMuted);

    return NexaCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: AppTypography.titleM.copyWith(color: colors.onSurface),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Primeiro vale a colocação no grupo. Entre atletas na mesma '
                  'colocação, vale a campanha por jogo.',
                  style: AppTypography.bodyS
                      .copyWith(color: colors.onSurfaceMuted),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    SizedBox(
                        width: _placeWidth, child: Text('#', style: header)),
                    Expanded(child: Text('ATLETA', style: header)),
                    _stat('PTS/J', header),
                    _stat('SP/J', header),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final row in rows) ...[
            _OverallRow(row: row, name: athletes.nameOf(row.teamId)),
            if (row.place == cutAfter && cutAfter < rows.length)
              KobCutLine(label: 'Até aqui: ${words.qualifiedPlural}'),
          ],
        ],
      ),
    );
  }
}

Widget _stat(String value, TextStyle style) => SizedBox(
      width: _statWidth,
      child: Text(value, textAlign: TextAlign.right, style: style),
    );

class _OverallRow extends StatelessWidget {
  const _OverallRow({required this.row, required this.name});

  final KobOverallRow row;
  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final number = AppTypography.monoMeta.copyWith(color: colors.onSurface);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: row.isMine ? AppColors.brand.withValues(alpha: 0.12) : null,
        borderRadius: AppRadii.smAll,
      ),
      child: Row(
        children: [
          SizedBox(
            width: _placeWidth,
            child: Text(
              '${row.place}',
              style: number.copyWith(
                color: row.qualifying
                    ? colors.readableTone(AppColors.win)
                    : colors.onSurfaceMuted,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.isMine ? '$name · você' : name,
                  style: AppTypography.bodyM.copyWith(
                    color: colors.onSurface,
                    fontWeight: row.isMine ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                Text(
                  row.groupPlace,
                  style: AppTypography.bodyS
                      .copyWith(color: colors.onSurfaceMuted),
                ),
              ],
            ),
          ),
          _stat(row.pointsPerGame, number),
          _stat(row.balancePerGame, number),
        ],
      ),
    );
  }
}
