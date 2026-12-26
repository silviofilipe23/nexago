import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import 'team_profile_palette.dart';
import 'team_profile_section_parts.dart';

/// Os quatro números da equipe: o aproveitamento manda, os outros apoiam.
class TeamProfileNumbers extends StatelessWidget {
  const TeamProfileNumbers({super.key, required this.history});

  /// Sem jogo não há aproveitamento.
  static const String _none = '—';

  final TeamProfileHistoryView history;

  @override
  Widget build(BuildContext context) {
    final stats = history.stats;
    final known = history.isReady;
    final loading = history.isLoading;
    final points = NumberFormat.decimalPattern('pt_BR').format(stats.points);

    // Sem histórico não há zero a mostrar: traço ou, carregando, um bloco.
    String? value(String text) => loading ? null : (known ? text : _none);

    final cells = [
      _Number(
        value: value(stats.games == 0 ? _none : '${stats.winRatePercent}%'),
        label: 'de vitória',
        big: true,
      ),
      _Number(
        value: value('${stats.games}'),
        label: stats.games == 1 ? 'jogo' : 'jogos',
      ),
      _Number(
        value: value('${stats.titles}'),
        label: stats.titles == 1 ? 'título' : 'títulos',
      ),
      _Number(value: points, label: stats.points == 1 ? 'ponto' : 'pontos'),
    ];

    return LayoutBuilder(
      builder: (_, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, cell) in cells.indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                cell,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({required this.value, required this.label, this.big = false});

  /// Nulo enquanto carrega.
  final String? value;
  final String label;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    final value = this.value;
    final isNone = value == TeamProfileNumbers._none;
    return Semantics(
      container: true,
      label: switch (value) {
        null => '$label: carregando',
        TeamProfileNumbers._none => '$label: sem dados',
        _ => '$value $label',
      },
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (value == null)
            TeamProfileSkeletonGroup(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: big ? 5 : 11),
                child: NexaSkeleton(
                  width: big ? 78 : 34,
                  height: big ? 34 : 22,
                ),
              ),
            )
          else
            Text(
              value,
              maxLines: 1,
              style: AppTypography.mono(
                fontSize: big && !isNone ? 50 : 27,
                fontWeight: FontWeight.w800,
                letterSpacing: isNone ? 0 : (big ? -3.5 : -1.2),
                height: 44 / (big && !isNone ? 50 : 27),
                color: isNone ? palette.muted : palette.ink,
              ),
            ),
          const SizedBox(height: 3),
          TeamProfileSupportText(label, maxLines: 1),
        ],
      ),
    );
  }
}
