import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';

import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_phases_view.dart';
import '../../../domain/kob/kob_words.dart';
import '../../../domain/tournament_match.dart';
import 'kob_match_meta.dart';

/// Uma rodada do rodízio: quem joga com quem, contra quem, e quem folga.
class KobRoundCard extends StatelessWidget {
  const KobRoundCard({
    super.key,
    required this.round,
    required this.title,
    required this.athletes,
    required this.words,
    required this.myTeamIds,
    required this.onOpenMatch,
  });

  final KobRoundView round;
  final String title;
  final KobAthletes athletes;
  final KobWords words;
  final Set<String> myTeamIds;
  final ValueChanged<String> onOpenMatch;

  /// O que a rodada significa para o atleta, numa frase.
  String? _myLine() {
    if (round.mySitsOut) return 'Você folga nesta rodada.';
    for (final match in round.matches) {
      final info = match.kob;
      if (info == null) continue;
      for (final id in myTeamIds) {
        final partner = info.partnerOf(id);
        if (partner == null) continue;
        final rivals = athletes.namesOf(info.opponentsOf(id), separator: ' e ');
        return 'Você joga com ${athletes.nameOf(partner)} contra $rivals.';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final myLine = _myLine();
    final isMine = myLine != null;

    return NexaCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      side: isMine ? BorderSide(color: colors.brandText) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title.toUpperCase(),
            style: AppTypography.eyebrow.copyWith(color: colors.onSurfaceMuted),
          ),
          if (myLine != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              myLine,
              style: AppTypography.bodyM.copyWith(
                color: colors.brandText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          for (final match in round.matches) ...[
            const SizedBox(height: AppSpacing.sm),
            KobGameRow(
              match: match,
              athletes: athletes,
              words: words,
              myTeamIds: myTeamIds,
              onTap: () => onOpenMatch(match.id),
            ),
          ],
          if (round.sitsOut.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Folga: ${athletes.namesOf(round.sitsOut, separator: ', ')}',
              style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Um jogo: os dois lados com o placar, e horário/quadra embaixo.
class KobGameRow extends StatelessWidget {
  const KobGameRow({
    super.key,
    required this.match,
    required this.athletes,
    required this.words,
    required this.myTeamIds,
    required this.onTap,
    this.sideLabels,
  });

  final TournamentMatch match;
  final KobAthletes athletes;
  final KobWords words;
  final Set<String> myTeamIds;
  final VoidCallback onTap;

  /// Texto pronto de cada lado ([A, B]); sem ele, os nomes do elenco.
  final List<String>? sideLabels;

  String _sideLabel(String side) {
    final labels = sideLabels;
    if (labels != null) return labels[side == 'A' ? 0 : 1];
    final info = match.kob;
    final ids = side == 'A' ? info?.sideA : info?.sideB;
    if (info != null && !info.isVacant && ids != null) {
      return athletes.namesOf(ids);
    }
    final description =
        (side == 'A' ? match.teamADescription : match.teamBDescription)
                ?.trim() ??
            '';
    return description.isEmpty ? 'A definir' : words.sideText(description);
  }

  String _score(String side) {
    if (!match.isCompleted && !match.isInProgress) return '';
    return match.sets.map((set) => side == 'A' ? set.a : set.b).join('  ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final info = match.kob;
    final isVacant = info == null || info.isVacant;
    final winner = match.isCompleted ? match.winnerSide : null;
    String? mySide;
    for (final id in myTeamIds) {
      mySide ??= match.sideOfTeam(id);
    }
    final meta = kobMatchMeta(match);

    Widget side(String key) {
      final won = winner == key;
      final score = _score(key);
      return Row(
        children: [
          Expanded(
            child: Text(
              _sideLabel(key),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyM.copyWith(
                color: mySide == key
                    ? colors.brandText
                    : (isVacant ? colors.onSurfaceMuted : colors.onSurface),
                fontWeight:
                    won || mySide == key ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          if (score.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              score,
              style: AppTypography.monoStat.copyWith(
                color: won ? colors.onSurface : colors.onSurfaceMuted,
              ),
            ),
          ],
          if (won) ...[
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.check_rounded,
              size: 16,
              color: colors.readableTone(AppColors.win),
            ),
          ],
        ],
      );
    }

    return Semantics(
      button: !isVacant,
      child: InkWell(
        // Vaga ainda não é partida de ninguém: não há detalhe para abrir.
        onTap: isVacant ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              side('A'),
              const SizedBox(height: AppSpacing.xs),
              side('B'),
              if (meta.isNotEmpty || match.isInProgress) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        meta,
                        style: AppTypography.bodyS.copyWith(
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                    ),
                    KobMatchStatusChip(match: match),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
