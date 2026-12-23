import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_list_status_pill.dart';
import 'poster_atoms.dart';

/// "Ao vivo agora": os jogos em quadra, com o placar de cada lado.
class PosterLiveRail extends StatelessWidget {
  const PosterLiveRail({
    super.key,
    required this.matches,
    required this.onOpen,
  });

  static const double _cardWidth = 280;
  static const double _gap = 12;

  final List<PosterLiveMatch> matches;
  final ValueChanged<PosterLiveMatch> onOpen;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const PosterSectionHeader(title: 'Ao vivo agora'),
        const SizedBox(height: 4),
        if (matches.length == 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: _LiveCard(
              match: matches.first,
              onTap: () => onOpen(matches.first),
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const _CardSnapPhysics(step: _cardWidth + _gap),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            // No máximo 6 cartões: medir todos sai barato e deixa a faixa com
            // a altura do mais alto, em qualquer tamanho de texto.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < matches.length; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    SizedBox(
                      width: _cardWidth,
                      child: _LiveCard(
                        match: matches[i],
                        onTap: () => onOpen(matches[i]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Para sempre com um cartão alinhado à margem.
class _CardSnapPhysics extends ScrollPhysics {
  const _CardSnapPhysics({required this.step, super.parent});

  final double step;

  @override
  _CardSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _CardSnapPhysics(step: step, parent: buildParent(ancestor));

  double _targetFor(ScrollMetrics position, double velocity) {
    final page = position.pixels / step;
    final tolerance = toleranceFor(position).velocity;
    final target = velocity > tolerance
        ? page.ceilToDouble()
        : velocity < -tolerance
        ? page.floorToDouble()
        : page.roundToDouble();
    return (target * step).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final target = _targetFor(position, velocity);
    if (target == position.pixels) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: toleranceFor(position),
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

class _LiveCard extends StatelessWidget {
  const _LiveCard({required this.match, required this.onTap});

  final PosterLiveMatch match;
  final VoidCallback onTap;

  String get _semantics {
    final a = int.tryParse(match.scoreA);
    final b = int.tryParse(match.scoreB);
    final score = a == null || b == null
        ? '${match.teamA} contra ${match.teamB}, sem placar'
        : '${match.teamA} $a, ${match.teamB} $b';
    return [
      if (match.isMine) 'Seu jogo ao vivo' else 'Ao vivo',
      if (match.courtLabel.isNotEmpty) match.courtLabel,
      if (match.phaseLine.isNotEmpty) match.phaseLine,
      score,
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final a = int.tryParse(match.scoreA) ?? 0;
    final b = int.tryParse(match.scoreB) ?? 0;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: _semantics,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.themeColors.surfaceRaised,
          borderRadius: AppRadii.xlAll,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _LiveCardTop(match: match),
              const SizedBox(height: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (match.phaseLine.isNotEmpty) ...[
                    _PhaseLine(text: match.phaseLine),
                    const SizedBox(height: 4),
                  ],
                  _TeamScore(
                    team: match.teamA,
                    score: match.scoreA,
                    trailing: a < b,
                  ),
                  _TeamScore(
                    team: match.teamB,
                    score: match.scoreB,
                    trailing: b < a,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveCardTop extends StatelessWidget {
  const _LiveCardTop({required this.match});

  final PosterLiveMatch match;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        // O ponto pulsando já diz que é agora: no jogo do atleta o selo diz
        // de quem é, e o nome da quadra não disputa espaço.
        SpotlightListStatusPill(
          label: match.isMine ? 'Seu jogo' : 'Ao vivo',
          tone: SpotlightTone.live,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            match.courtLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
              height: 20 / 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _PhaseLine extends StatelessWidget {
  const _PhaseLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: posterSecondary(context),
        height: 16 / 12,
      ),
    );
  }
}

/// Um lado do placar. [trailing] = está atrás: fica no cinza de apoio.
class _TeamScore extends StatelessWidget {
  const _TeamScore({
    required this.team,
    required this.score,
    required this.trailing,
  });

  final String team;
  final String score;
  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final ink = trailing
        ? posterSecondary(context)
        : context.themeColors.onSurface;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        children: [
          Expanded(
            child: Text(
              team,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 14,
                color: ink,
                height: 20 / 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            score,
            maxLines: 1,
            style: AppTypography.mono(
              fontSize: 22,
              color: ink,
              height: 28 / 22,
            ),
          ),
        ],
      ),
    );
  }
}
