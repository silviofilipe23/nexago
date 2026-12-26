import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import 'team_profile_palette.dart';

/// A arte da capa. Decorativa: quem carrega o significado é o nome da equipe.
class TeamProfileCoverImage extends StatelessWidget {
  const TeamProfileCoverImage({super.key, required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) => Image.asset(
    asset,
    fit: BoxFit.cover,
    excludeFromSemantics: true,
    // Asset fora do bundle: o palco já tem o fundo pintado por baixo.
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );
}

/// A mesma arte, só com o que passa na frente do nome. Recorta em coordenadas
/// da imagem: acompanha qualquer escala ou deslocamento aplicado por fora.
class TeamProfileCoverCutout extends StatelessWidget {
  const TeamProfileCoverCutout({
    super.key,
    required this.asset,
    required this.cutouts,
  });

  final String asset;
  final List<List<Offset>> cutouts;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _CutoutClipper(cutouts),
    child: TeamProfileCoverImage(asset: asset),
  );
}

class _CutoutClipper extends CustomClipper<Path> {
  const _CutoutClipper(this.cutouts);

  final List<List<Offset>> cutouts;

  @override
  Path getClip(Size size) {
    final path = Path();
    for (final outline in cutouts) {
      path.addPolygon([
        for (final point in outline) point.scale(size.width, size.height),
      ], true);
    }
    return path;
  }

  @override
  bool shouldReclip(_CutoutClipper oldClipper) => oldClipper.cutouts != cutouts;
}

/// Fundo da capa quando o esporte não tem arte.
class TeamProfilePaintedCover extends StatelessWidget {
  const TeamProfilePaintedCover({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(0.9, 0.35),
        radius: 1.1,
        colors: [AppColors.brandPressed, TeamProfileStageColors.ground],
        stops: [0, 0.85],
      ),
    ),
    child: SizedBox.expand(),
  );
}
