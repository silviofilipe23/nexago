import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_edge.dart';

/// Aviso de cadastro no topo do mosaico: por que os torneios estão bloqueados,
/// o que falta e o botão que resolve. Mesmos casos e destinos do
/// `TournamentAccessBanner`.
class HubMosaicAccessBanner extends StatelessWidget {
  const HubMosaicAccessBanner({super.key, required this.access});

  final TournamentAccessState access;

  /// Sem mensagem de bloqueio não há o que avisar.
  static bool shouldShow(TournamentAccessState access) =>
      !access.canAccess && access.blockMessage != null;

  /// Acima disto o botão desce para a própria linha.
  static const double _stackedTextScale = 1.2;

  void _resolve(BuildContext context) {
    if (!access.onboardingCompleted) {
      context.go(AppRoutes.athleteOnboardingWelcome);
    } else {
      context.pushNamed(AppRouteNames.athleteCompleteProfile);
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = access.blockMessage;
    if (message == null) return const SizedBox.shrink();
    final palette = HubMosaicPalette.of(context);
    final steps = access.missingStepTitles;
    final stacked =
        MediaQuery.textScalerOf(context).scale(10) / 10 > _stackedTextScale;
    final button = _ResolveButton(
      label: access.onboardingCompleted
          ? 'Completar perfil'
          : 'Continuar cadastro',
      onTap: () => _resolve(context),
    );

    return HubMosaicTileEdge(
      radius: HubMosaicMetrics.tileRadius,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(
          color: palette.brandFill,
          borderRadius: BorderRadius.circular(HubMosaicMetrics.tileRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              style: AppTypography.soraRegular(
                fontSize: 14,
                letterSpacing: -0.35,
                height: 17 / 14,
                color: palette.onBrand,
              ),
            ),
            const SizedBox(height: 2),
            if (stacked) ...[
              if (steps.isNotEmpty) _MissingSteps(titles: steps),
              const SizedBox(height: 8),
              button,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: steps.isEmpty
                        ? const SizedBox.shrink()
                        : _MissingSteps(titles: steps),
                  ),
                  const SizedBox(width: 12),
                  button,
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _MissingSteps extends StatelessWidget {
  const _MissingSteps({required this.titles});

  final List<String> titles;

  /// Marrom sobre o laranja: legível sem competir com a mensagem.
  static const Color _eyebrowColor = Color(0xFF431900);

  /// Duas linhas: o primeiro passo sozinho e o resto junto.
  String get _lines => [
        titles.first,
        if (titles.length > 1) titles.skip(1).join(' · ')
      ].join('\n');

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'PASSOS PENDENTES',
          style: AppTypography.mono(
            fontSize: 10,
            letterSpacing: 0.4,
            height: 1.4,
            color: _eyebrowColor,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          _lines,
          style: AppTypography.soraRegular(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
            height: 14 / 11,
            color: HubMosaicPalette.of(context).onBrand,
          ),
        ),
      ],
    );
  }
}

class _ResolveButton extends StatelessWidget {
  const _ResolveButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: HubMosaicPalette.of(context).onBrand,
        foregroundColor: AppColors.white,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: const StadiumBorder(),
        elevation: 0,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 13,
          letterSpacing: -0.3,
          color: AppColors.white,
        ),
      ),
    );
  }
}
