import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_palette.dart';
import 'duel_metrics.dart';
import 'duel_results_sheet.dart';

/// Carregando no formato da tela: a quadra, o pé e a folha fechada nos mesmos
/// lugares, para nada pular quando os jogos chegam.
class DuelSectionSkeleton extends StatelessWidget {
  const DuelSectionSkeleton({
    super.key,
    required this.topInset,
    required this.bottomInset,
  });

  final double topInset;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final sheet = DuelResultsSheet.peekHeight(context) + bottomInset;
    return Semantics(
      container: true,
      label: 'Carregando',
      child: ExcludeSemantics(
        // O bloco de skeleton pulsa sempre; parado quando o aparelho pede
        // menos movimento.
        child: TickerMode(
          enabled: !MediaQuery.disableAnimationsOf(context),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: EdgeInsets.only(top: topInset, bottom: sheet),
                child: const NexaContentWidth(
                  maxWidth: RankingMetrics.maxContentWidth,
                  child: _Stage(),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: _Sheet(height: sheet),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage();

  static const double _segment = 6;
  static const double _title = 24;
  static const double _line = 14;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: DuelStageMetrics.maxTextScale,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final metrics = DuelStageMetrics.resolve(
          availableHeight: constraints.maxHeight,
          contentWidth: constraints.maxWidth,
          textScaler: MediaQuery.textScalerOf(context),
        );
        final courtTop =
            metrics.pagerTop + metrics.legendHeight + metrics.density.legendGap;
        return ClipRect(
          child: Stack(
            children: [
              _block(
                top: metrics.density.segmentsCenter - _segment / 2,
                child: const NexaSkeleton(height: _segment),
              ),
              _block(
                top:
                    metrics.density.titleTop +
                    (DuelStageMetrics.tapTarget - _title) / 2,
                child: const NexaSkeleton(width: 180, height: _title),
              ),
              _block(
                top: metrics.pagerTop + (metrics.legendHeight - _line) / 2,
                alignment: Alignment.center,
                child: const NexaSkeleton(width: 200, height: _line),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: courtTop,
                child: ClipPath(
                  clipper: const _CourtShape(),
                  child: NexaSkeleton(
                    width: double.infinity,
                    height: metrics.courtHeight,
                    radius: BorderRadius.zero,
                  ),
                ),
              ),
              _block(
                top: metrics.footerTop + (metrics.footerHeight - _line) / 2,
                alignment: Alignment.center,
                child: const NexaSkeleton(width: 160, height: _line),
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _block({
    required double top,
    required Widget child,
    Alignment alignment = Alignment.centerLeft,
  }) => Positioned(
    left: DuelStageMetrics.gutter,
    right: DuelStageMetrics.gutter,
    top: top,
    child: Align(alignment: alignment, child: child),
  );
}

/// A quadra em perspectiva: mais estreita ao fundo.
class _CourtShape extends CustomClipper<Path> {
  const _CourtShape();

  static const double _farInset = 44 / 390;
  static const double _nearInset = 6 / 390;

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width * _farInset, 0)
    ..lineTo(size.width * (1 - _farInset), 0)
    ..lineTo(size.width * (1 - _nearInset), size.height)
    ..lineTo(size.width * _nearInset, size.height)
    ..close();

  @override
  bool shouldReclip(_CourtShape oldClipper) => false;
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.height});

  static const double _top = 24;
  static const double _title = 20;

  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    decoration: const BoxDecoration(
      color: RankingPalette.sheet,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(RankingMetrics.sheetCorner),
      ),
    ),
    child: const NexaContentWidth(
      maxWidth: RankingMetrics.maxContentWidth,
      child: Align(
        alignment: Alignment.topLeft,
        child: NexaSkeleton(
          width: 120,
          height: _title,
          margin: EdgeInsets.only(left: RankingMetrics.gutter, top: _top),
        ),
      ),
    ),
  );
}
