import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import 'podium_palette.dart';
import 'podium_stage_metrics.dart';

/// Os nomes acima dos avatares, com o selo "Você" de quem está logado.
///
/// Cada nome ocupa até duas linhas; se o conjunto passar de [maxHeight]
/// (quatro linhas mais o selo, ou fonte ampliada) ele encolhe em vez de
/// invadir o topo da tela.
class PodiumNames extends StatelessWidget {
  const PodiumNames({
    super.key,
    required this.lines,
    required this.isViewer,
    required this.width,
    required this.maxHeight,
    required this.fontSize,
    required this.lineHeight,
    required this.collapse,
    this.gap = 10,
  });

  static const int _maxLinesPerName = 2;

  final List<String> lines;
  final bool isViewer;
  final double width;
  final double maxHeight;
  final double fontSize;
  final double lineHeight;
  final double collapse;

  /// Respiro até os avatares.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final opacity = PodiumStageMetrics.nameOpacity(collapse);
    if (opacity == 0 || maxHeight <= gap) return const SizedBox.shrink();
    final palette = PodiumPalette.of(context);

    return Opacity(
      opacity: opacity,
      child: Transform.scale(
        scale: PodiumStageMetrics.crowdScale(collapse),
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight - gap),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isViewer) const _ViewerPill(),
                    for (final line in lines)
                      Text(
                        line,
                        maxLines: _maxLinesPerName,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTypography.soraRegular(
                          fontSize: fontSize,
                          color: palette.ink,
                          height: lineHeight / fontSize,
                          letterSpacing: -0.2,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewerPill extends StatelessWidget {
  const _ViewerPill();

  @override
  Widget build(BuildContext context) {
    final palette = PodiumPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: palette.viewerPill,
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        'Você',
        maxLines: 1,
        style: AppTypography.soraRegular(
          fontSize: 11,
          color: palette.onViewerPill,
          height: 16 / 11,
        ),
      ),
    );
  }
}
