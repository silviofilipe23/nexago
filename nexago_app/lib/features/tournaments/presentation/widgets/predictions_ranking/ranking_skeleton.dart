import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import 'ranking_body_geometry.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';
import 'ranking_stage_backdrop.dart';

/// Carregando no formato da tela: os três degraus e o começo da folha.
class RankingSkeleton extends StatelessWidget {
  const RankingSkeleton({
    super.key,
    required this.topInset,
    required this.bottomInset,
  });

  /// Altura da linha comum da classificação: com ela a folha carrega já no
  /// repouso da tela pronta, sem pular quando os dados chegam.
  static const double _firstRowExtent = 64;

  /// Do alto do corpo até a base da barra do topo.
  final double topInset;

  /// Área segura de baixo, ou a folga da navegação do Focus.
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Carregando',
      child: ExcludeSemantics(
        // O bloco de skeleton pulsa sempre; parado quando o aparelho pede
        // menos movimento.
        child: TickerMode(
          enabled: !MediaQuery.disableAnimationsOf(context),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sheetTop = RankingBodyGeometry(
                height: constraints.maxHeight,
                topInset: topInset,
                bottomInset: bottomInset,
                lineup: false,
                firstRowExtent: _firstRowExtent,
              ).restTop;
              final stage = sheetTop - topInset;
              return Stack(
                fit: StackFit.expand,
                children: [
                  // O mesmo véu do palco: a foto não escurece de repente.
                  ClipRect(
                    child: RankingStageScrim(
                      height: rankingScrimHeight(
                        topInset: topInset,
                        body: stage,
                      ),
                      closing: 0,
                    ),
                  ),
                  Positioned(
                    top: topInset,
                    left: 0,
                    right: 0,
                    height: stage,
                    child: _Steps(stageHeight: stage),
                  ),
                  Positioned.fill(top: sheetTop, child: const _Sheet()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A silhueta do pódio, na ordem 2º, 1º, 3º.
class _Steps extends StatelessWidget {
  const _Steps({required this.stageHeight});

  static const double _topShare = 0.5;
  static const double _sideShare = 0.4;

  final double stageHeight;

  @override
  Widget build(BuildContext context) {
    final side = _Step(height: stageHeight * _sideShare, avatar: 62);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 2,
      children: [
        Expanded(flex: 124, child: side),
        Expanded(
          flex: 142,
          child: _Step(height: stageHeight * _topShare, avatar: 80),
        ),
        Expanded(flex: 124, child: side),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.height, required this.avatar});

  final double height;
  final double avatar;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      NexaSkeleton.circle(size: avatar),
      const SizedBox(height: 4),
      NexaSkeleton(
        width: double.infinity,
        height: height,
        radius: BorderRadius.zero,
      ),
    ],
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet();

  static const int _rows = 6;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: RankingPalette.sheet,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(RankingMetrics.sheetCorner),
        ),
      ),
      child: SingleChildScrollView(
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        child: NexaContentWidth(
          maxWidth: RankingMetrics.maxContentWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(
                height: RankingMetrics.sheetHeader,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: NexaSkeleton(
                    width: 156,
                    height: 20,
                    margin: EdgeInsets.only(left: RankingMetrics.gutter),
                  ),
                ),
              ),
              for (var i = 0; i < _rows; i++) const _Row(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(
      horizontal: RankingMetrics.gutter,
      vertical: 10,
    ),
    child: Row(
      children: [
        NexaSkeleton(width: 24),
        SizedBox(width: 20),
        NexaSkeleton.circle(size: 44),
        SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(widthFactor: 0.6, child: NexaSkeleton()),
              SizedBox(height: 8),
              FractionallySizedBox(
                widthFactor: 0.8,
                child: NexaSkeleton(height: 11),
              ),
            ],
          ),
        ),
        SizedBox(width: 20),
        NexaSkeleton(width: 32, height: 20),
      ],
    ),
  );
}
