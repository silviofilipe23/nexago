import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import 'public_profile_glass.dart';
import 'public_profile_metrics.dart';
import 'public_profile_palette.dart';

/// A doca de vidro na zona do polegar, com a ação principal da tela.
///
/// [tucked] a guarda abaixo da tela: quem já segue não precisa dela enquanto lê
/// a folha.
class PublicProfileDock extends StatelessWidget {
  const PublicProfileDock({
    super.key,
    required this.metrics,
    required this.tucked,
    required this.child,
  });

  static const double _fade = 12;
  static const double _pad = 5;

  final PublicProfileMetrics metrics;
  final bool tucked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final height =
        metrics.dockInset + PublicProfileMetrics.dockHeight + _fade;
    final dock = SizedBox(
      height: height,
      child: Stack(
        children: [
          // O conteúdo some por baixo da doca, e o esmaecido não rouba o toque.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.44],
                    colors: [palette.sheet.withValues(alpha: 0), palette.sheet],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: metrics.dockInset,
            height: PublicProfileMetrics.dockHeight,
            child: NexaContentWidth(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: AppRadii.pillAll,
                    border: Border.all(color: palette.dockEdge),
                  ),
                  child: PublicProfileGlass(
                    color: palette.dockGlass,
                    child: Padding(
                      padding: const EdgeInsets.all(_pad),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return IgnorePointer(
      ignoring: tucked,
      child: ExcludeSemantics(
        excluding: tucked,
        child: ExcludeFocus(
          excluding: tucked,
          child: AnimatedSlide(
            offset: Offset(0, tucked ? 1.1 : 0),
            duration: reduceMotion ? Duration.zero : AppMotion.slow,
            curve: const Cubic(0.2, 0.9, 0.25, 1),
            child: dock,
          ),
        ),
      ),
    );
  }
}
