import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_pulse.dart';
import 'season_style.dart';

extension SeasonMarkKindState on LeagueSeasonMarkKind {
  /// Etapa já encerrada, com ou sem resultado de quem olha.
  bool get isDone => switch (this) {
    LeagueSeasonMarkKind.doneWithResult ||
    LeagueSeasonMarkKind.doneMissed ||
    LeagueSeasonMarkKind.done => true,
    LeagueSeasonMarkKind.live ||
    LeagueSeasonMarkKind.open ||
    LeagueSeasonMarkKind.upcoming ||
    LeagueSeasonMarkKind.grandFinal => false,
  };
}

/// Um disco do trilho. O da página atual fica aceso, qualquer que seja o tipo.
class SeasonRailDisc extends StatelessWidget {
  const SeasonRailDisc({
    super.key,
    required this.mark,
    required this.isCurrent,
  });

  static const double size = 36;
  static const double topGap = 2;
  static const double _ringWidth = 2;
  static const double _iconSize = 18;

  /// Cinza dos discos sobre o fundo da tela (#2A2A30 no escuro).
  static const double _fillAlpha = 0.16;

  final LeagueSeasonMark mark;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final look = _lookOf(context);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SeasonPulse(
            active: mark.kind == LeagueSeasonMarkKind.live && !isCurrent,
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.base,
              curve: AppMotion.curve,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: look.fill,
                border: Border.all(color: look.ring, width: _ringWidth),
              ),
            ),
          ),
          Center(child: _content(look.ink)),
        ],
      ),
    );
  }

  Widget _content(Color ink) {
    final icon = switch (mark.kind) {
      LeagueSeasonMarkKind.doneMissed => Icons.remove_rounded,
      LeagueSeasonMarkKind.done => Icons.check_rounded,
      LeagueSeasonMarkKind.grandFinal => Icons.emoji_events_outlined,
      LeagueSeasonMarkKind.doneWithResult ||
      LeagueSeasonMarkKind.live ||
      LeagueSeasonMarkKind.open ||
      LeagueSeasonMarkKind.upcoming => null,
    };
    if (icon != null) return Icon(icon, size: _iconSize, color: ink);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          mark.label,
          maxLines: 1,
          style: SeasonStyle.text(
            14,
            20,
            weight: FontWeight.w800,
            color: ink,
            spacing: -0.3,
          ),
        ),
      ),
    );
  }

  ({Color fill, Color ring, Color ink}) _lookOf(BuildContext context) {
    final colors = context.themeColors;
    final canvas = colors.canvas;
    final gray = Color.alphaBlend(
      colors.onSurface.withValues(alpha: _fillAlpha),
      canvas,
    );
    if (isCurrent) {
      return (fill: colors.onSurface, ring: colors.onSurface, ink: canvas);
    }
    return switch (mark.kind) {
      LeagueSeasonMarkKind.doneWithResult => (
        fill: gray,
        ring: gray,
        ink: colors.onSurface,
      ),
      LeagueSeasonMarkKind.done => (
        fill: gray,
        ring: gray,
        ink: posterSecondary(context),
      ),
      LeagueSeasonMarkKind.doneMissed => (
        fill: canvas,
        ring: gray,
        ink: colors.onSurfaceMuted,
      ),
      LeagueSeasonMarkKind.live => (
        fill: canvas,
        ring: colors.live,
        ink: colors.live,
      ),
      LeagueSeasonMarkKind.open => (
        fill: canvas,
        ring: colors.win,
        ink: colors.win,
      ),
      LeagueSeasonMarkKind.upcoming => (
        fill: canvas,
        ring: gray,
        ink: posterSecondary(context),
      ),
      LeagueSeasonMarkKind.grandFinal => (
        fill: canvas,
        ring: gray,
        ink: colors.pending,
      ),
    };
  }
}
