import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_fit.dart';
import 'season_style.dart';

/// Pódio da etapa em degraus, na ordem do contrato (2º, 1º, 3º). Cada degrau
/// abre o perfil da equipe.
class SeasonStagePodium extends StatelessWidget {
  const SeasonStagePodium({
    super.key,
    required this.steps,
    required this.onOpenTeam,
    required this.fit,
  });

  final List<LeagueStagePodiumStep> steps;
  final ValueChanged<String> onOpenTeam;
  final SeasonFit fit;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 6,
    children: [
      for (final step in steps)
        Expanded(
          child: PosterPressable(
            onTap: () => onOpenTeam(step.teamId),
            semanticLabel: step.semanticLabel,
            child: _Step(step: step, fit: fit),
          ),
        ),
    ],
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.step, required this.fit});

  final LeagueStagePodiumStep step;
  final SeasonFit fit;

  double get _height {
    final (first, second, third) = switch (fit) {
      SeasonFit.roomy => (92.0, 68.0, 48.0),
      SeasonFit.normal => (64.0, 48.0, 36.0),
      SeasonFit.compact => (56.0, 42.0, 30.0),
    };
    return switch (step.place) {
      1 => first,
      2 => second,
      _ => third,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final isChampion = step.place == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _InitialsStack(initials: step.initials)),
        const SizedBox(height: 6),
        for (final name in step.nameLines)
          Text(
            name,
            textAlign: TextAlign.center,
            style: SeasonStyle.text(
              11,
              14,
              weight: FontWeight.w600,
              color: colors.onSurface,
              spacing: -0.2,
            ),
          ),
        const SizedBox(height: 8),
        Container(
          height: _height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isChampion
                ? AppColors.brand.withValues(alpha: 0.20)
                : colors.onSurface.withValues(alpha: SeasonStyle.fillAlpha),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.md),
            ),
          ),
          child: Text(
            step.placeLabel,
            style: SeasonStyle.text(
              16,
              20,
              weight: FontWeight.w800,
              color: _placeInk(colors, isChampion: isChampion),
            ),
          ),
        ),
      ],
    );
  }

  static Color _placeInk(AppThemeColors colors, {required bool isChampion}) {
    if (!isChampion) return colors.onSurface;
    return colors.isDark ? AppColors.brandHover : colors.brandText;
  }
}

/// Discos com as iniciais, sobrepostos; encolhem se o degrau for estreito.
class _InitialsStack extends StatelessWidget {
  const _InitialsStack({required this.initials});

  static const int _maxDiscs = 4;
  static const double _overlap = 4;
  static const double _ring = 2;

  /// Dupla em discos de 36; equipe maior em discos menores.
  static const double _pairSize = 36;
  static const double _teamSize = 28;

  final List<String> initials;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final shown = initials.take(_maxDiscs).toList(growable: false);
    if (shown.isEmpty) return const SizedBox.shrink();
    final size = shown.length > 2 ? _teamSize : _pairSize;
    final step = size - _overlap;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: size + step * (shown.length - 1),
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (index, text) in shown.indexed)
              Positioned(
                left: index * step,
                child: _disc(colors, text, size, hasRing: index > 0),
              ),
          ],
        ),
      ),
    );
  }

  Widget _disc(
    AppThemeColors colors,
    String text,
    double size, {
    required bool hasRing,
  }) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: SeasonStyle.solidFill(colors),
      boxShadow: [
        if (hasRing)
          BoxShadow(color: colors.surfaceRaised, spreadRadius: _ring),
      ],
    ),
    child: MediaQuery.withNoTextScaling(
      child: Text(
        text,
        maxLines: 1,
        style: SeasonStyle.text(
          11,
          16,
          weight: FontWeight.w700,
          color: colors.onSurface,
        ),
      ),
    ),
  );
}
