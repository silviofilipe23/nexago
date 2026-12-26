import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/time/nexago_event_timezone.dart';
import '../../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import '../../../domain/match_history/athlete_match_history_models.dart';
import '../../../domain/match_history/public_profile_match_score.dart';
import 'public_profile_palette.dart';
import 'public_profile_section_parts.dart';

/// As partidas de um torneio, com o placar em colunas de set.
class PublicProfileMatchCard extends StatelessWidget {
  const PublicProfileMatchCard({
    super.key,
    required this.group,
    required this.athleteName,
    this.onMatchTap,
  });

  final PublicProfileMatchGroup group;

  /// Nome do lado do atleta quando a equipe não foi resolvida.
  final String athleteName;

  /// Só o dono abre a partida.
  final ValueChanged<String>? onMatchTap;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final days = {for (final m in group.matches) _Day.of(m.playedAt)}.toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(
        kPublicProfileCardMargin,
        0,
        kPublicProfileCardMargin,
        10,
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: BoxDecoration(
        color: palette.tile,
        borderRadius: BorderRadius.circular(kPublicProfileCardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  group.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    height: 20 / 14.5,
                    color: palette.ink,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(_period(days), style: _detailStyle(palette)),
            ],
          ),
          const SizedBox(height: 2),
          for (final (i, match) in group.matches.indexed)
            DecoratedBox(
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : Border(top: BorderSide(color: palette.divider)),
              ),
              child: _Match(
                match: match,
                athleteName: athleteName,
                // Com mais de um dia no torneio, cada jogo diz o seu.
                day: days.length > 1 ? _Day.of(match.playedAt).label : null,
                onTap: onMatchTap == null ? null : () => onMatchTap!(match.id),
              ),
            ),
        ],
      ),
    );
  }

  /// "20 dez" · "28 e 29 nov" · "27 a 29 nov". As partidas vêm da mais recente
  /// para a mais antiga e um cartão nunca sai do mês.
  static String _period(List<_Day> days) {
    final last = days.first;
    final first = days.last;
    if (days.length == 1) return last.label;
    final link = last.day - first.day == 1 ? 'e' : 'a';
    return '${first.day} $link ${last.label}';
  }
}

TextStyle _detailStyle(PublicProfilePalette palette) =>
    AppTypography.soraRegular(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      height: 22 / 12.5,
      color: palette.tileMuted,
    );

@immutable
class _Day {
  const _Day(this.day, this.month);

  factory _Day.of(DateTime instant) {
    final local = toNexagoEventLocal(instant);
    return _Day(
      local.day,
      DateFormat('MMM', 'pt_BR').format(local).replaceAll('.', ''),
    );
  }

  final int day;
  final String month;

  String get label => '$day $month';

  @override
  bool operator ==(Object other) =>
      other is _Day && other.day == day && other.month == month;

  @override
  int get hashCode => Object.hash(day, month);
}

class _Match extends StatelessWidget {
  const _Match({
    required this.match,
    required this.athleteName,
    required this.day,
    required this.onTap,
  });

  final AthleteMatchHistoryItem match;
  final String athleteName;
  final String? day;
  final VoidCallback? onTap;

  String get _side {
    final team = match.teamLabel?.trim() ?? '';
    if (team.isNotEmpty) return team;
    return [athleteName, ?match.partnerLabel].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final score = PublicProfileMatchScore.tryParse(match.scoreDisplay);
    final result = match.isWin ? 'Vitória' : 'Derrota';
    final stage = [?(match.phaseLabel ?? match.stageLabel), ?day].join(' · ');
    // Sem placar em números ("W.O."), o texto vai ao lado do resultado.
    final raw = match.scoreDisplay.trim();
    final note = score == null && raw.isNotEmpty && raw != '—' ? raw : null;
    final spoken = [
      if (stage.isNotEmpty) stage,
      '$result: $_side contra ${match.opponentLabel}',
      if (score != null)
        '${score.mine} a ${score.theirs}'
      else
        ?note,
      if (score != null && score.sets.isNotEmpty)
        'sets ${score.sets.map((s) => '${s.mine} a ${s.theirs}').join(', ')}',
    ].join('. ');
    final body = Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  stage,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _detailStyle(palette),
                ),
              ),
              Text(
                [result, ?note].join(' · '),
                style: _detailStyle(palette).copyWith(
                  fontWeight: FontWeight.w700,
                  color: match.isWin ? palette.win : palette.loss,
                ),
              ),
            ],
          ),
          _SideRow(
            name: _side,
            isAthlete: true,
            won: match.isWin,
            total: score?.mine,
            sets: [
              for (final s in score?.sets ?? const [])
                (points: s.mine, won: s.mine > s.theirs),
            ],
          ),
          _SideRow(
            name: match.opponentLabel,
            isAthlete: false,
            won: !match.isWin,
            total: score?.theirs,
            sets: [
              for (final s in score?.sets ?? const [])
                (points: s.theirs, won: s.theirs > s.mine),
            ],
          ),
        ],
      ),
    );
    return onTap == null
        ? Semantics(
            container: true,
            label: spoken,
            excludeSemantics: true,
            child: body,
          )
        : PosterPressable(semanticLabel: spoken, onTap: onTap, child: body);
  }
}

class _SideRow extends StatelessWidget {
  const _SideRow({
    required this.name,
    required this.isAthlete,
    required this.won,
    required this.total,
    required this.sets,
  });

  final String name;

  /// O lado do dono do perfil, sempre em destaque.
  final bool isAthlete;
  final bool won;
  final int? total;
  final List<({int points, bool won})> sets;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 30),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 15.5,
                fontWeight: isAthlete ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: -0.4,
                color: isAthlete ? palette.ink : palette.softInk,
              ),
            ),
          ),
          for (final set in sets)
            _Figure(
              set.points,
              width: 32,
              style: AppTypography.mono(
                fontSize: 15,
                fontWeight: set.won ? FontWeight.w800 : FontWeight.w600,
                letterSpacing: -0.4,
                color: set.won ? palette.ink : palette.tileMuted,
              ),
            ),
          if (total case final total?)
            _Figure(
              total,
              width: 42,
              style: AppTypography.mono(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
                height: 30 / 25,
                color: won ? palette.ink : palette.tileMuted,
              ),
            ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.value, {required this.width, required this.style});

  final int value;
  final double width;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text('$value', maxLines: 1, style: style),
        ),
      );
}
