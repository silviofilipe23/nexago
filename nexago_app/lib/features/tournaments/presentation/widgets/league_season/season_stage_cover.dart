import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../discovery_spotlight/spotlight_list_cover.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_fit.dart';
import 'season_pulse.dart';
import 'season_style.dart';

/// O alto da página: a capa escurecida com o texto claro por cima. No escuro
/// ela se funde ao cartão; no claro termina num corte reto. A altura é a do
/// [child].
class SeasonStageCover extends StatelessWidget {
  const SeasonStageCover({
    super.key,
    required this.child,
    required this.sport,
    required this.fit,
    this.coverUrl,
    this.onTap,
    this.backdrop,
    this.topVeil = 0.20,
    this.middleVeil = 0,
    this.stops = const [0, 0.33, 0.70, 0.97],
  });

  /// Nas artes do esporte a pessoa fica à direita do quadro.
  static const Alignment _artAlignment = Alignment(0.9, 0);

  static const double _lowVeilDark = 0.72;
  static const double _lowVeilLight = 0.80;
  static const double _footVeilLight = 0.92;

  /// Da capa ao bloco seguinte.
  static double gapBelow(BuildContext context, SeasonFit fit) =>
      context.themeColors.isDark ? fit.blockGap : fit.coverGap;

  final Widget child;
  final String sport;
  final SeasonFit fit;
  final String? coverUrl;

  /// Toque na foto. O leitor de tela usa o botão do nome do torneio.
  final VoidCallback? onTap;

  /// No lugar da capa (Grande Final sem capa).
  final Widget? backdrop;
  final double topVeil;
  final double middleVeil;
  final List<double> stops;

  @override
  Widget build(BuildContext context) {
    final isDark = context.themeColors.isDark;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: onTap,
            child: ExcludeSemantics(child: _picture(context)),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            SeasonStyle.cardPadding,
            fit.padding,
            SeasonStyle.cardPadding,
            isDark ? 0 : fit.coverFoot,
          ),
          child: child,
        ),
      ],
    );
  }

  Widget _picture(BuildContext context) {
    final colors = context.themeColors;
    final hasPhoto = coverUrl?.trim().isNotEmpty ?? false;
    return Stack(
      fit: StackFit.expand,
      children: [
        // No escuro, um ponto antes do fim: a borda da foto vazaria sob o
        // degradê.
        Positioned.fill(
          bottom: colors.isDark ? 1 : 0,
          child:
              backdrop ??
              LayoutBuilder(
                builder: (context, constraints) => SpotlightListCover(
                  coverUrl: coverUrl,
                  sport: sport,
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  alignment: hasPhoto ? Alignment.center : _artAlignment,
                ),
              ),
        ),
        _veil(colors),
      ],
    );
  }

  Widget _veil(AppThemeColors colors) {
    final isDark = colors.isDark;
    final ink = isDark ? colors.surfaceRaised : AppColors.canvas;
    final low = isDark ? _lowVeilDark : _lowVeilLight;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: stops,
          colors: [
            ink.withValues(alpha: topVeil),
            ink.withValues(alpha: middleVeil),
            ink.withValues(alpha: low),
            ink.withValues(alpha: isDark ? 1 : _footVeilLight),
          ],
        ),
      ),
    );
  }
}

/// "Etapa 6" e o selo de estado, no alto da capa.
class SeasonStageHeader extends StatelessWidget {
  const SeasonStageHeader({
    super.key,
    required this.stageLabel,
    required this.statusLabel,
    required this.statusTone,
    this.pulses = false,
    this.isDone = false,
  });

  final String stageLabel;
  final String statusLabel;
  final SpotlightTone statusTone;
  final bool pulses;

  /// Encerrada: um visto no lugar do ponto.
  final bool isDone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              stageLabel,
              style: SeasonStyle.text(
                16,
                24,
                weight: FontWeight.w700,
                color: AppColors.white,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(flex: 2, child: _pill()),
      ],
    );
  }

  Widget _pill() {
    final ink = spotlightToneOnPhoto(statusTone);
    return Align(
      alignment: Alignment.centerRight,
      heightFactor: 1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 24),
        padding: EdgeInsets.fromLTRB(isDone ? 8 : 10, 3, 10, 3),
        decoration: BoxDecoration(
          color: AppColors.canvas.withValues(alpha: 0.82),
          borderRadius: AppRadii.pillAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isDone)
              Icon(Icons.check_rounded, size: 14, color: ink)
            else
              SeasonPulse(
                active: pulses,
                child: SizedBox.square(
                  dimension: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: ink,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            SizedBox(width: isDone ? 4 : 6),
            Flexible(
              child: Text(
                statusLabel,
                style: SeasonStyle.text(
                  11,
                  14,
                  weight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Número ou palavra gigante da capa. Não cresce com a letra do aparelho e
/// encolhe até caber na largura.
class SeasonGiantText extends StatelessWidget {
  const SeasonGiantText({
    super.key,
    required this.value,
    required this.size,
    required this.line,
    required this.spacing,
  });

  final String value;
  final double size;
  final double line;
  final double spacing;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        value,
        maxLines: 1,
        style: SeasonStyle.text(
          size,
          line,
          weight: FontWeight.w800,
          color: AppColors.white,
          spacing: spacing,
        ),
      ),
    ),
  );
}

/// Nome, data e lugar do torneio sobre a capa; com [onTap], um botão que abre
/// o torneio.
class SeasonTournamentInfo extends StatelessWidget {
  const SeasonTournamentInfo({
    super.key,
    required this.name,
    required this.lines,
    required this.onTap,
    this.nameSize = 22,
    this.nameLine = 28,
    this.nameSpacing = -0.8,
  });

  final String name;
  final List<String> lines;

  /// Nulo em etapa sem torneio ligado: vira só texto.
  final VoidCallback? onTap;
  final double nameSize;
  final double nameLine;
  final double nameSpacing;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final line in lines)
        if (line.isNotEmpty) line,
    ];
    return PosterPressable(
      onTap: onTap,
      semanticLabel: '${[name, ...shown].join('. ')}. Abrir torneio',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: SeasonStyle.minTap,
          minWidth: double.infinity,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (name.isNotEmpty) ...[
              Text(
                name,
                style: SeasonStyle.text(
                  nameSize,
                  nameLine,
                  weight: FontWeight.w800,
                  color: AppColors.white,
                  spacing: nameSpacing,
                ),
              ),
              const SizedBox(height: 4),
            ],
            for (final line in shown)
              Text(
                line,
                style: SeasonStyle.text(
                  13,
                  20,
                  color: SeasonStyle.photoSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
