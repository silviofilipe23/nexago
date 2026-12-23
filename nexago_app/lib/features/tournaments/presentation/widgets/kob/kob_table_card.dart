import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';

import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_phases_view.dart';
import '../../../domain/kob/kob_round_scores.dart';
import '../../../domain/kob/kob_words.dart';
import '../nexa_duo_avatars.dart';
import 'kob_round_score_strip.dart';

const _placeWidth = 22.0;
const _statWidth = 30.0;
const _balanceWidth = 40.0;
const _avatarSize = 24.0;

/// Abaixo desta largura de tela a foto sai da linha: o nome vale mais.
const _compactBreakpoint = 360.0;

/// Tabela INDIVIDUAL de um grupo: uma linha por atleta, com a linha de corte.
///
/// Quatro números por linha, os mesmos do portal: jogos, vitórias, saldo e
/// pontos. Derrotas ficam de fora (são jogos menos vitórias) para o nome do
/// atleta caber num celular de 320 px.
class KobTableCard extends StatelessWidget {
  const KobTableCard({
    super.key,
    required this.table,
    required this.title,
    required this.athletes,
    required this.words,
    this.scoresOf,
  });

  final KobTableView table;
  final String title;
  final KobAthletes athletes;
  final KobWords words;

  /// Os pontos de cada rodada do atleta, embaixo da linha dele. `null` = só a
  /// tabela (em "Fases" os jogos já vêm logo depois).
  final List<KobRoundScore> Function(String teamId)? scoresOf;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final cutAfter = table.cutAfter;

    return NexaCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppTypography.titleM.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (table.complete)
                  Text(
                    'ENCERRADO',
                    style: AppTypography.eyebrow.copyWith(
                      color: colors.readableTone(AppColors.win),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const _HeaderRow(),
          for (final row in table.rows) ...[
            _AthleteRow(
              row: row,
              athletes: athletes,
              showAvatar:
                  MediaQuery.sizeOf(context).width >= _compactBreakpoint,
              scores: scoresOf?.call(row.teamId) ?? const [],
            ),
            if (cutAfter != null && row.place == cutAfter)
              KobCutLine(label: 'Até aqui: ${words.qualifiedPlural}'),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Text(
              'J jogos · V vitórias · SP saldo de pontos · PTS pontos',
              style: AppTypography.bodyS.copyWith(
                color: colors.onSurfaceMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.eyebrow.copyWith(
      color: context.themeColors.onSurfaceMuted,
    );
    Widget stat(String label, [double width = _statWidth]) => SizedBox(
          width: width,
          child: Text(label, textAlign: TextAlign.center, style: style),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          SizedBox(width: _placeWidth, child: Text('#', style: style)),
          Expanded(child: Text('ATLETA', style: style)),
          stat('J'),
          stat('V'),
          stat('SP', _balanceWidth),
          stat('PTS', _balanceWidth),
        ],
      ),
    );
  }
}

class _AthleteRow extends StatelessWidget {
  const _AthleteRow({
    required this.row,
    required this.athletes,
    required this.showAvatar,
    required this.scores,
  });

  final KobTableRowView row;
  final KobAthletes athletes;
  final bool showAvatar;
  final List<KobRoundScore> scores;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final player = athletes.playerOf(row.teamId);
    final stats = row.row;
    final balance = stats.balance;
    final numberStyle = AppTypography.monoMeta.copyWith(
      color: colors.onSurface,
    );
    Widget stat(String value, {double width = _statWidth, TextStyle? style}) =>
        SizedBox(
          width: width,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: style ?? numberStyle,
          ),
        );

    final name = athletes.nameOf(row.teamId);

    return Semantics(
      label: '${row.place}º lugar, $name${row.isMine ? ' (você)' : ''}'
          '${row.qualifying ? ', dentro do corte' : ''}',
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: row.isMine ? AppColors.brand.withValues(alpha: 0.12) : null,
          borderRadius: AppRadii.smAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: _placeWidth,
                  child: Text(
                    '${row.place}',
                    style: AppTypography.monoMeta.copyWith(
                      color: row.qualifying
                          ? colors.readableTone(AppColors.win)
                          : colors.onSurfaceMuted,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (player != null && showAvatar) ...[
                  NexaDuoAvatars(players: [player], size: _avatarSize),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyM.copyWith(
                            color: colors.onSurface,
                            fontWeight:
                                row.isMine ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      // Fora do texto do nome: num nome longo, o que encurta é o
                      // nome, nunca a marca de que a linha é do atleta.
                      if (row.isMine) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'VOCÊ',
                          style: AppTypography.eyebrow.copyWith(
                            color: colors.brandText,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                stat('${stats.played}'),
                stat('${stats.wins}'),
                stat(balance > 0 ? '+$balance' : '$balance',
                    width: _balanceWidth),
                stat(
                  '${stats.points}',
                  width: _balanceWidth,
                  style: numberStyle.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            if (scores.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(
                  left: _placeWidth,
                  top: AppSpacing.sm,
                ),
                child: KobRoundScoreStrip(scores: scores),
              ),
          ],
        ),
      ),
    );
  }
}

/// A linha de corte: quem está acima dela passa de fase.
class KobCutLine extends StatelessWidget {
  const KobCutLine({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tone = colors.readableTone(AppColors.win);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Flexible(
            child: Text(
              label.toUpperCase(),
              style: AppTypography.eyebrow.copyWith(color: tone),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Container(height: 1, color: tone)),
        ],
      ),
    );
  }
}
