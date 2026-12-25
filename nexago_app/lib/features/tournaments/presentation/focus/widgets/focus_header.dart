import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_day_progress.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_detail_tabs_logic.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../focus_palette.dart';

/// Cabeçalho do Focus: a barra segmentada do dia, o × e "Torneio · Categoria"
/// com o "3 de 4" à direita.
///
/// Assina as partidas sozinho: a casca só escuta o que decide as abas, e um
/// ponto marcado no torneio não a reconstrói por causa desta barra.
class FocusHeader extends ConsumerStatefulWidget {
  const FocusHeader({
    super.key,
    required this.tournament,
    required this.tournamentId,
    required this.athleteTeamIds,
    required this.categoryName,
    required this.onCategoryTap,
    required this.onExit,
  });

  /// `null` enquanto carrega ou quando o torneio não existe.
  final TournamentDetail? tournament;
  final String tournamentId;
  final Set<String> athleteTeamIds;
  final String? categoryName;

  /// `null` para quem joga uma categoria só: aí o nome é só texto.
  final VoidCallback? onCategoryTap;
  final VoidCallback onExit;

  static const double _barTop = 4;
  static const double _barHeight = 4;
  static const double _barGap = 4;
  static const double _rowHeight = 48;

  /// Quanto o degradê da base avança sobre o conteúdo.
  static const double fade = 8;

  /// Altura sem o degradê: onde o conteúdo das seções começa.
  static double heightOf(BuildContext context) =>
      MediaQuery.paddingOf(context).top +
      _barTop +
      _barHeight +
      _barGap +
      _rowHeight;

  @override
  ConsumerState<FocusHeader> createState() => _FocusHeaderState();
}

class _FocusHeaderState extends ConsumerState<FocusHeader> {
  Timer? _ticker;

  /// O segmento da próxima partida enche com o passar do tempo. De meio em meio
  /// minuto basta: um segmento tem uns 80 px para um intervalo de uma hora.
  void _syncTicker(bool needed) {
    if (needed == (_ticker != null)) return;
    _ticker?.cancel();
    _ticker = needed
        ? Timer.periodic(const Duration(seconds: 30), (_) {
            if (mounted) setState(() {});
          })
        : null;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  FocusDayProgress _progress() {
    final tournament = widget.tournament;
    if (tournament == null) return FocusDayProgress.empty;
    final cards =
        ref
            .watch(tournamentMatchCardsProvider(widget.tournamentId))
            .valueOrNull ??
        const [];
    final now = DateTime.now();
    return focusDayProgressOf(
      focusDayMatchesOf(
        [for (final c in cards) c.match],
        widget.athleteTeamIds,
        now,
        tournamentRunningToday: tournamentIsEventToday(tournament, now),
      ),
      widget.athleteTeamIds,
      now,
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress();
    _syncTicker(progress.segments.any((s) => s.fraction != null));
    final height = FocusHeader.heightOf(context) + FocusHeader.fade;

    return DecoratedBox(
      // Opaco sob o texto e some na base: a lista rola por baixo e o halo da
      // chamada apaga aos poucos, sem corte reto.
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.canvas,
            AppColors.canvas,
            AppColors.canvas.withValues(alpha: 0),
          ],
          stops: [0, 1 - 2 * FocusHeader.fade / height, 1],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + FocusHeader._barTop,
          bottom: FocusHeader.fade,
        ),
        child: NexaContentWidth(
          child: Column(
            key: const Key('focus-header-content'),
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: FocusHeader._barHeight,
                child: progress.total == 0
                    ? null
                    : Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.screenH,
                        ),
                        child: _DayBar(progress: progress),
                      ),
              ),
              const SizedBox(height: FocusHeader._barGap),
              // Linha de altura fixa: acima disto o nome do torneio vira "O…" e o "3 de 4"
              // não cabe em 320 px.
              SizedBox(
                height: FocusHeader._rowHeight,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.md,
                      right: AppSpacing.screenH,
                    ),
                    child: Row(
                      children: [
                        _ExitButton(onTap: widget.onExit),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _Title(
                            tournamentName:
                                widget.tournament?.name.trim() ?? '',
                            categoryName: widget.categoryName,
                            onCategoryTap: widget.onCategoryTap,
                          ),
                        ),
                        if (progress.total > 0) ...[
                          const SizedBox(width: AppSpacing.sm),
                          ExcludeSemantics(
                            child: Text(
                              '${progress.position} de ${progress.total}',
                              maxLines: 1,
                              style: AppTypography.mono(
                                fontSize: 12,
                                color: AppColors.onSurfaceMuted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExitButton extends StatelessWidget {
  const _ExitButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Sair do Modo Focus',
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkResponse(
            onTap: onTap,
            radius: 24,
            // Círculo de 32 num alvo de 48: é a única saída da tela.
            child: const SizedBox.square(
              dimension: 48,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSheet,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 32,
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({
    required this.tournamentName,
    required this.categoryName,
    required this.onCategoryTap,
  });

  final String tournamentName;
  final String? categoryName;
  final VoidCallback? onCategoryTap;

  @override
  Widget build(BuildContext context) {
    final category = categoryName?.trim() ?? '';
    final muted = AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      color: AppColors.onSurfaceMuted,
    );

    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          if (tournamentName.isNotEmpty)
            Flexible(
              child: Text(
                tournamentName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurface,
                ),
              ),
            ),
          if (category.isNotEmpty) ...[
            if (tournamentName.isNotEmpty) Text(' · ', style: muted),
            // A categoria entra na conta antes do nome: quem corta com
            // reticências é o torneio, que o atleta já sabe qual é.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.5),
              child: onCategoryTap == null
                  ? Text(
                      category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    )
                  : _CategoryTrigger(name: category, onTap: onCategoryTap!),
            ),
          ],
        ],
      ),
    );
  }
}

/// A categoria em foco, com ⌄: abre a folha "Ver categoria". Só para quem joga
/// duas ou mais neste torneio; sem ele a outra categoria ficava inalcançável.
class _CategoryTrigger extends StatelessWidget {
  const _CategoryTrigger({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Trocar categoria',
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const Key('focus-category-pill'),
            onTap: onTap,
            borderRadius: AppRadii.pillAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: AppColors.onSurface,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Um segmento por partida do atleta no dia.
class _DayBar extends StatelessWidget {
  const _DayBar({required this.progress});

  final FocusDayProgress progress;

  /// Sem intervalo a medir (primeiro jogo do dia), só a ponta acesa: diz qual é
  /// a próxima sem fingir que o tempo andou.
  static const double _nextTip = 0.12;

  static (Color, double) _fillOf(FocusDaySegment s) => switch (s.kind) {
    FocusDaySegmentKind.win => (AppColors.win, 1),
    FocusDaySegmentKind.loss => (FocusPalette.lossTrack, 1),
    FocusDaySegmentKind.played => (AppColors.onSurfaceMuted, 1),
    FocusDaySegmentKind.live => (AppColors.live, 1),
    FocusDaySegmentKind.next => (
      AppColors.brand,
      (s.fraction ?? 0).clamp(_nextTip, 1.0),
    ),
    FocusDaySegmentKind.upcoming => (FocusPalette.track, 0),
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Progresso do dia: jogo ${progress.position} de ${progress.total}',
      child: Row(
        children: [
          for (final (index, segment) in progress.segments.indexed) ...[
            if (index > 0) const SizedBox(width: 4),
            Expanded(child: _bar(context, segment)),
          ],
        ],
      ),
    );
  }

  Widget _bar(BuildContext context, FocusDaySegment segment) {
    final (color, fraction) = _fillOf(segment);
    return ClipRRect(
      borderRadius: AppRadii.pillAll,
      child: ColoredBox(
        color: FocusPalette.track,
        child: SizedBox(
          height: FocusHeader._barHeight,
          child: AnimatedFractionallySizedBox(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.slow,
            curve: AppMotion.curve,
            alignment: Alignment.centerLeft,
            widthFactor: fraction,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: AppRadii.pillAll,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}
