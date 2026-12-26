import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import 'team_profile_palette.dart';
import 'team_profile_section_parts.dart';

/// "Fase atual": os últimos jogos, com o mais recente maior e cheio.
class TeamProfileFormSection extends StatelessWidget {
  const TeamProfileFormSection({super.key, required this.form});

  static const double _latestShare = 1.7;

  final TeamRecentForm form;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TeamProfileSectionTitle(
          'Fase atual',
          trailing: Text(
            form.streakLabel,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: form.isWinning ? palette.win : palette.loss,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          image: true,
          label: _spokenResults(),
          excludeSemantics: true,
          child: Row(
            children: [
              for (final (i, won) in form.lastResults.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  flex: ((i == 0 ? _latestShare : 1) * 10).round(),
                  child: _Result(won: won, isLast: i == 0),
                ),
              ],
              // Equipe nova: quem ainda não jogou cinco deixa o vão no fim.
              for (var i = form.lastResults.length; i < 5; i++) ...[
                const SizedBox(width: 6),
                const Spacer(flex: 10),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const TeamProfileSupportText('Último jogo'),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: TeamProfileSupportText(form.totalLabel, maxLines: 1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _spokenResults() {
    final results = form.lastResults
        .map((won) => won ? 'vitória' : 'derrota')
        .join(', ');
    return form.lastResults.length == 1
        ? 'Último jogo: $results'
        : 'Últimos ${form.lastResults.length} jogos, do mais recente ao mais '
              'antigo: $results';
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.won, required this.isLast});

  final bool won;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final tone = TeamProfilePalette.of(
      context,
    ).result(won: won, isLast: isLast);
    return Container(
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone.fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        won ? 'V' : 'D',
        style: AppTypography.mono(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: tone.ink,
        ),
      ),
    );
  }
}
