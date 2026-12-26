import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_bracket_trail.dart';
import '../tournament_match_card_premium_skin.dart';
import 'trail_labels.dart';
import 'trail_shared.dart';

/// O herói quando não há próximo jogo: título, vice, 3º, eliminação ou a
/// espera pelo mata-mata. Mesmo peso do bilhete do jogo — é o fim da história
/// do atleta no torneio, não um aviso de lista vazia.
class TrailOutcomeHero extends StatelessWidget {
  const TrailOutcomeHero({
    super.key,
    required this.data,
    required this.onOpenMatch,
  });

  final TrailData data;
  final ValueChanged<String> onOpenMatch;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final trail = data.trail;
    final last = trail.played.lastOrNull;
    final me = last == null ? null : data.athleteOf(last.match);
    final pair = (me?.players.length ?? 2) > 1;

    final stopped = trail.stoppedAtPhaseLabel?.trim() ?? '';
    // O atleta para em UMA semifinal; o plural é o título da fase na chave.
    final stoppedAt = stopped == 'Semifinais' ? 'Semifinal' : stopped;

    final look = switch (trail.outcome) {
      BracketTrailOutcome.champion => _Look(
          eyebrow: 'Fim de torneio',
          title: pair ? 'Campeões' : '1º lugar',
          titleSize: 48,
          icon: Icons.emoji_events_rounded,
          fill: kMatchCardGold,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFE9A8), kMatchCardGold],
            stops: [0, 0.65],
          ),
          ink: const Color(0xFF241A00),
        ),
      BracketTrailOutcome.runnerUp => _Look(
          eyebrow: 'Fim de torneio',
          title: pair ? 'Vice-campeões' : '2º lugar',
          titleSize: 38,
          icon: Icons.workspace_premium_rounded,
          fill: const Color(0xFFC9CDD6),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF2F4F8), Color(0xFFB4B9C4)],
          ),
          ink: const Color(0xFF15171C),
        ),
      BracketTrailOutcome.thirdPlace => const _Look(
          eyebrow: 'Fim de torneio',
          title: '3º lugar',
          titleSize: 48,
          icon: Icons.workspace_premium_rounded,
          fill: kMatchCardBronze,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF3C9A8), kMatchCardBronze],
            stops: [0, 0.65],
          ),
          ink: Color(0xFF2A1608),
        ),
      BracketTrailOutcome.eliminated => _Look(
          eyebrow: 'Fim da campanha',
          // "Parou em" + a fase solta: serve a "Quartas de final", "Repescagem R2" ou
          // "Fase de grupos" sem precisar concordar com nenhuma.
          lead: stoppedAt.isEmpty ? null : 'Parou em',
          title: stoppedAt.isEmpty ? 'Sem próximos jogos' : stoppedAt,
          titleSize: 32,
          icon: Icons.flag_rounded,
          fill: colors.surfaceSheet,
          ink: colors.onSurface,
          body: data.categoryIsOpen
              ? 'A disputa continua. Acompanhe os jogos na chave completa.'
              : 'Veja na chave completa como terminou a categoria.',
        ),
      // `inPlay` sem partida atual só acontece com dado incompleto. O texto não
      // promete um próximo jogo: a categoria pode ter acabado nos grupos.
      BracketTrailOutcome.awaitingBracket ||
      BracketTrailOutcome.inPlay =>
        _Look(
          eyebrow: 'Sua campanha',
          title: 'Sem jogo marcado agora',
          titleSize: 30,
          icon: Icons.event_note_rounded,
          fill: colors.surfaceSheet,
          ink: colors.onSurface,
          iconInk: colors.trailAccent,
          body: 'Quando houver um novo jogo seu nesta categoria, ele aparece '
              'aqui.',
        ),
    };

    final metal = look.gradient != null;
    final soft = metal ? look.ink : colors.trailSoft;
    final card = TrailStackedTicket(
      fill: look.fill,
      gradient: look.gradient,
      line: look.ink.withValues(alpha: metal ? 0.28 : 0.16),
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TrailEyebrow(
                  left: look.eyebrow,
                  leftColor: metal ? look.ink : look.iconInk ?? soft,
                ),
              ),
              Icon(
                look.icon,
                size: metal ? 44 : 28,
                color: look.iconInk ?? look.ink,
              ),
            ],
          ),
          SizedBox(height: metal ? 10 : 12),
          if (look.lead != null)
            Text(
              look.lead!,
              style: AppTypography.soraRegular(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 20 / 15,
                color: soft,
              ),
            ),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: metal
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: _title(look),
                  )
                : _title(look),
          ),
          if (look.body != null) ...[
            const SizedBox(height: 8),
            Text(
              look.body!,
              style: AppTypography.bodyM.copyWith(color: soft),
            ),
          ],
          if (metal && me != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (me.players.isNotEmpty) ...[
                  TrailAvatars(side: me),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    me.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      height: 1.25,
                      color: look.ink,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      bottom: _Campaign(data: data, last: last, ink: look.ink, soft: soft),
    );

    if (last == null) return card;
    return TrailPressable(
      onTap: () => onOpenMatch(last.match.id),
      semanticLabel: [
        look.eyebrow,
        [look.lead, look.title].nonNulls.join(' '),
        '${trail.wins} vitórias e ${trail.losses} derrotas',
        if (look.body != null) look.body!,
        'Abrir o último jogo',
      ].join('. '),
      child: card,
    );
  }

  Widget _title(_Look look) => Text(
        look.title,
        style: AppTypography.soraRegular(
          fontSize: look.titleSize,
          fontWeight: FontWeight.w800,
          letterSpacing: look.titleSize > 32 ? -2 : -0.8,
          height: 1.15,
          color: look.ink,
        ),
      );
}

class _Look {
  const _Look({
    required this.eyebrow,
    required this.title,
    required this.titleSize,
    required this.icon,
    required this.fill,
    required this.ink,
    this.gradient,
    this.iconInk,
    this.body,
    this.lead,
  });

  final String eyebrow;
  final String title;
  final double titleSize;
  final IconData icon;
  final Color fill;
  final Gradient? gradient;
  final Color ink;
  final Color? iconInk;
  final String? body;

  /// Linha curta que introduz o título.
  final String? lead;
}

/// Campanha em números e o último jogo dela.
class _Campaign extends StatelessWidget {
  const _Campaign({
    required this.data,
    required this.last,
    required this.ink,
    required this.soft,
  });

  final TrailData data;
  final BracketTrailStep? last;
  final Color ink;
  final Color soft;

  @override
  Widget build(BuildContext context) {
    final step = last;
    return Row(
      children: [
        _Stat(
          value: data.trail.wins,
          label: data.trail.wins == 1 ? 'vitória' : 'vitórias',
          ink: ink,
          soft: soft,
        ),
        const SizedBox(width: 18),
        _Stat(
          value: data.trail.losses,
          label: data.trail.losses == 1 ? 'derrota' : 'derrotas',
          ink: ink,
          soft: soft,
        ),
        const SizedBox(width: 18),
        if (step != null)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  [
                    trailPhaseShort(step.phaseLabel),
                    trailScoreOf(step.match, data.trail.teamId),
                  ].where((text) => text.isNotEmpty).join(' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                    color: ink,
                  ),
                ),
                Text(
                  'contra ${data.opponentOf(step).inSentence}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 16 / 12,
                    color: soft,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    required this.ink,
    required this.soft,
  });

  final int value;
  final String label;
  final Color ink;
  final Color soft;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: AppTypography.mono(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.1,
              color: ink,
            ),
          ),
          Text(
            label,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 16 / 12,
              color: soft,
            ),
          ),
        ],
      );
}
