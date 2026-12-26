import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import 'public_profile_metrics.dart';
import 'public_profile_palette.dart';

/// Vidro fosco em pílula ou círculo.
class PublicProfileGlass extends StatelessWidget {
  const PublicProfileGlass({
    super.key,
    required this.child,
    this.color = PublicProfileStageColors.glass,
    this.sigma = 20,
  });

  final Widget child;
  final Color color;
  final double sigma;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: const ShapeBorderClipper(shape: StadiumBorder()),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: ColoredBox(color: color, child: child),
        ),
      );
}

/// Botão redondo de vidro sobre a capa (Voltar, Compartilhar).
class PublicProfileGlassButton extends StatelessWidget {
  const PublicProfileGlassButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;

  /// Dica no toque longo e nome lido pelo leitor de tela.
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: PosterPressable(
          semanticLabel: tooltip,
          onTap: onTap,
          child: PublicProfileGlass(
            child: SizedBox.square(
              dimension: PublicProfileMetrics.barHeight,
              child: Icon(icon, size: 20, color: PublicProfileStageColors.ink),
            ),
          ),
        ),
      );
}
