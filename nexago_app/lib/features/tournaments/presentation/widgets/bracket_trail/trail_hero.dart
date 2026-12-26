import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_bracket_trail.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_display.dart';
import '../tournament_match_live_badge.dart';
import 'trail_labels.dart';
import 'trail_shared.dart';

/// O herói da trilha: em um segundo, QUANDO, ONDE e CONTRA QUEM.
class TrailHero extends StatelessWidget {
  const TrailHero({
    super.key,
    required this.data,
    required this.step,
    required this.onOpenMatch,
  });

  final TrailData data;
  final BracketTrailStep step;
  final ValueChanged<String> onOpenMatch;

  @override
  Widget build(BuildContext context) {
    final match = step.match;
    final called = match.isOnCourt && !match.isInProgress;
    final clock = TrailClock.of(match, data.now);
    final opponent = data.opponentOf(step);
    final court = matchCourtLabelForCard(match);

    return TrailPressable(
      onTap: () => onOpenMatch(match.id),
      semanticLabel: _spoken(match, called, clock, opponent, court),
      child: called
          ? _CourtCall(data: data, step: step, opponent: opponent, court: court)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TrailEyebrow(
                  left: match.isInProgress
                      ? 'Seu jogo ao vivo'
                      : 'Seu próximo jogo',
                  leftColor:
                      match.isInProgress ? context.themeColors.live : null,
                  leading: match.isInProgress
                      ? const TournamentMatchCardLiveDot(size: 8)
                      : null,
                  right: _matchTag(step),
                ),
                const SizedBox(height: 10),
                _Headline(data: data, match: match, clock: clock, court: court),
                const SizedBox(height: 14),
                _VersusTicket(data: data, step: step, opponent: opponent),
              ],
            ),
    );
  }

  String _spoken(
    TournamentMatch match,
    bool called,
    TrailClock clock,
    TrailSide opponent,
    String court,
  ) {
    final row = data.rowOf(match);
    final mineIsA = data.athleteIsSideA(match) ?? true;
    final mine = mineIsA ? row.sideA : row.sideB;
    final theirs = mineIsA ? row.sideB : row.sideA;
    final hour = trailHourOf(match);
    return [
      if (called)
        'Sua vez, chamada de quadra'
      else if (match.isInProgress)
        'Seu jogo ao vivo, ${mine.score} a ${theirs.score}'
      else
        'Seu próximo jogo, ${clock.spoken}',
      if (!called &&
          !match.isInProgress &&
          clock.kind == TrailClockKind.countdown)
        'às $hour',
      if (court.isNotEmpty) court,
      step.phaseLabel,
      if (match.matchNumber > 0) 'jogo ${match.matchNumber}',
      'contra ${opponent.inSentence}',
    ].join(', ');
  }
}

String _matchTag(BracketTrailStep step) => [
      if (step.match.matchNumber > 0) matchNumberLabelForCard(step.match),
      trailPhaseShort(step.phaseLabel),
    ].join(' · ');

/// A linha do número gigante: contagem (ou placar) à esquerda, hora e quadra
/// à direita, apoiadas na mesma base.
class _Headline extends StatelessWidget {
  const _Headline({
    required this.data,
    required this.match,
    required this.clock,
    required this.court,
  });

  final TrailData data;
  final TournamentMatch match;
  final TrailClock clock;
  final String court;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final live = match.isInProgress;
    final hour = trailHourOf(match);
    // Quando o número gigante JÁ é a hora, repeti-la ao lado só faria ruído.
    final showHour = !live &&
        hour.isNotEmpty &&
        (clock.kind == TrailClockKind.countdown ||
            clock.kind == TrailClockKind.now);
    final closedSets = live
        ? trailClosedSetsOf(match, sideA: data.athleteIsSideA(match) ?? true)
        : '';
    final caption = live ? _liveCaption() : clock.caption;

    // O número já é gigante: com a letra do sistema aumentada ele cresce só um
    // pouco, e quem ganha espaço é o texto pequeno.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (caption != null)
                    Text(
                      caption,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 16 / 13,
                        color: colors.trailSoft,
                      ),
                    ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: live ? _score(colors) : _clock(colors),
                  ),
                ],
              ),
            ),
            if (showHour || court.isNotEmpty || closedSets.isNotEmpty) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.44,
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (showHour)
                        Text(
                          hour,
                          style: AppTypography.mono(
                            fontSize: 28,
                            height: 32 / 28,
                            color: colors.onSurface,
                          ),
                        ),
                      if (closedSets.isNotEmpty)
                        Text(
                          closedSets,
                          textAlign: TextAlign.end,
                          style: AppTypography.mono(
                            fontSize: 15,
                            height: 20 / 15,
                            color: colors.trailSoft,
                          ),
                        ),
                      if (court.isNotEmpty)
                        Text(
                          court,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: AppTypography.soraRegular(
                            // Sem a hora em cima, a quadra assume o lugar dela.
                            fontSize: showHour ? 16 : 22,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            color: colors.onSurface,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _liveCaption() {
    final current = matchLiveCurrentSet(match);
    if (current == null) return 'Placar';
    if (current.superTiebreak) return 'Super tie-break';
    final sideA = data.athleteIsSideA(match) ?? true;
    final game = current.game;
    final points = game == null || (game.a == '0' && game.b == '0')
        ? null
        : sideA
            ? '${game.a}–${game.b}'
            : '${game.b}–${game.a}';
    final label = matchScoringProfile(match).bestOf > 1
        ? '${current.setNumber}º set'
        : 'Placar';
    if (points == null) return label;
    return '$label · ${current.tiebreak ? 'tie-break' : 'game'} $points';
  }

  Widget _score(AppThemeColors colors) {
    final row = data.rowOf(match);
    final mineIsA = data.athleteIsSideA(match) ?? true;
    final mine = mineIsA ? row.sideA.score : row.sideB.score;
    final theirs = mineIsA ? row.sideB.score : row.sideA.score;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: mine,
            style: TextStyle(color: colors.trailAccent),
          ),
          TextSpan(
            text: '–',
            style: TextStyle(color: colors.onSurfaceMuted),
          ),
          TextSpan(text: theirs),
        ],
      ),
      maxLines: 1,
      style: _giant(colors),
    );
  }

  Widget _clock(AppThemeColors colors) {
    switch (clock.kind) {
      case TrailClockKind.now:
        return Text(
          'Agora',
          style: AppTypography.soraRegular(
            fontSize: 56,
            fontWeight: FontWeight.w800,
            letterSpacing: -2,
            height: 1.15,
            color: colors.onSurface,
          ),
        );
      case TrailClockKind.unscheduled:
        return Text(
          'Horário\na definir',
          style: AppTypography.soraRegular(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            height: 1.12,
            color: colors.onSurface,
          ),
        );
      case TrailClockKind.countdown:
      case TrailClockKind.late:
      case TrailClockKind.otherDay:
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            for (final (i, part) in clock.parts.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Text(
                part,
                style: i.isEven
                    ? _giant(colors)
                    : AppTypography.mono(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
              ),
            ],
          ],
        );
    }
  }

  static TextStyle _giant(AppThemeColors colors) => AppTypography.mono(
        fontSize: 72,
        fontWeight: FontWeight.w800,
        letterSpacing: -4,
        height: 64 / 72,
        color: colors.onSurface,
      );
}

/// A quadra do jogo: o lado do atleta em laranja, a rede no meio, o adversário
/// do outro lado.
class _VersusTicket extends StatelessWidget {
  const _VersusTicket({
    required this.data,
    required this.step,
    required this.opponent,
  });

  final TrailData data;
  final BracketTrailStep step;
  final TrailSide opponent;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final match = step.match;
    final mineIsA = data.athleteIsSideA(match) ?? true;
    final theirId = mineIsA ? match.teamBId : match.teamAId;

    return CustomPaint(
      painter: TrailCourtPainter(
        fill: AppColors.brand,
        line: AppColors.black.withValues(alpha: 0.3),
        rightFill: colors.surfaceSheet,
        rightLine: colors.onSurface.withValues(alpha: 0.2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 124),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Half(
                  side: data.athleteOf(match),
                  note: data.lastWinOf(data.trail.teamId, match),
                  ink: AppColors.black,
                  noteInk: AppColors.black,
                  tag: 'VOCÊ',
                ),
              ),
              const TrailNet(axis: Axis.vertical),
              Expanded(
                child: _Half(
                  side: opponent,
                  note:
                      opponent.defined ? data.lastWinOf(theirId, match) : null,
                  ink: opponent.defined ? colors.onSurface : colors.trailSoft,
                  noteInk: colors.trailSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Half extends StatelessWidget {
  const _Half({
    required this.side,
    required this.note,
    required this.ink,
    required this.noteInk,
    this.tag,
  });

  final TrailSide side;
  final String? note;
  final Color ink;
  final Color noteInk;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 14, 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TrailAvatars(side: side, onBrand: tag != null),
              if (tag != null) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      tag!,
                      style: AppTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                side.name,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 16,
                  fontWeight: side.defined ? FontWeight.w800 : FontWeight.w600,
                  letterSpacing: -0.3,
                  height: 1.25,
                  color: ink,
                ),
              ),
              if (note != null) ...[
                const SizedBox(height: 2),
                Text(
                  note!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 16 / 12,
                    color: noteInk,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Chamada de quadra: nada compete com "vá para a Quadra 2". O bilhete inteiro
/// vira laranja e a contagem sai de cena.
class _CourtCall extends StatelessWidget {
  const _CourtCall({
    required this.data,
    required this.step,
    required this.opponent,
    required this.court,
  });

  final TrailData data;
  final BracketTrailStep step;
  final TrailSide opponent;
  final String court;

  @override
  Widget build(BuildContext context) {
    const ink = AppColors.black;
    final hour = trailHourOf(step.match);
    return TrailStackedTicket(
      fill: AppColors.brand,
      line: ink.withValues(alpha: 0.3),
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TrailEyebrow(
            left: 'Chamada de quadra',
            leftColor: ink,
            right: _matchTag(step),
            rightColor: ink,
            leading: const Icon(
              Icons.campaign_rounded,
              size: 18,
              color: ink,
            ),
          ),
          const SizedBox(height: 18),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  court.isEmpty ? 'É agora' : 'Sua vez',
                  style: AppTypography.soraRegular(
                    fontSize: 20,
                    height: 1.2,
                    color: ink,
                  ),
                ),
                Text(
                  court.isEmpty ? 'Sua vez' : court,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 54,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -2.4,
                    height: 1.1,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottom: Row(
        children: [
          if (opponent.defined && opponent.players.isNotEmpty) ...[
            TrailAvatars(side: opponent, onBrand: true),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hour.isEmpty ? 'Contra' : 'Contra · previsto $hour',
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 16 / 12,
                    color: ink,
                  ),
                ),
                Text(
                  opponent.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    height: 1.25,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: ink),
        ],
      ),
    );
  }
}
