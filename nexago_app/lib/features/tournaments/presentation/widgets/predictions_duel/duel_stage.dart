import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_metrics.dart';
import 'duel_footer.dart';
import 'duel_header.dart';
import 'duel_metrics.dart';
import 'duel_segments.dart';
import 'duel_stage_empty.dart';
import 'duel_stage_pager.dart';

/// O que o palco pede à seção.
@immutable
class DuelStageActions {
  const DuelStageActions({
    required this.onPick,
    required this.onGoTo,
    required this.onNext,
    required this.onBack,
    required this.onFinish,
    required this.onOpenQueue,
    required this.onOpenRules,
    required this.onLockedTap,
  });

  final void Function(String matchId, PredictionDuelSide side) onPick;

  /// Segmento, arrasto lateral ou "Você foi de…": vai ao jogo.
  final ValueChanged<String> onGoTo;
  final VoidCallback onNext;
  final VoidCallback onBack;

  /// O botão único do pé, com tudo palpitado.
  final VoidCallback onFinish;
  final VoidCallback onOpenQueue;
  final VoidCallback onOpenRules;
  final VoidCallback onLockedTap;
}

/// O palco do Duelo: segmentos, título, legenda do jogo, as quadras lado a
/// lado (arrastar passa de jogo) e o pé. Não inclui a folha de resultados.
class DuelStage extends StatelessWidget {
  const DuelStage({
    super.key,
    required this.view,
    required this.sport,
    required this.actions,
    required this.topInset,
    required this.bottomInset,
  });

  final PredictionDuelView view;
  final String sport;
  final DuelStageActions actions;

  /// Do alto da tela até onde o palco começa (a barra do topo fica por cima).
  final double topInset;

  /// Do pé da tela até onde o palco termina: a folha de resultados fechada.
  final double bottomInset;

  /// Os segmentos encostam 2 pontos para fora da margem: é a folga entre eles.
  static const double _segmentsGutter = DuelStageMetrics.gutter - 2;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: DuelStageMetrics.maxTextScale,
    child: Padding(
      padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            view.games.isEmpty ? _empty() : _stage(context, constraints),
      ),
    ),
  );

  Widget _stage(BuildContext context, BoxConstraints constraints) {
    final metrics = DuelStageMetrics.resolve(
      availableHeight: constraints.maxHeight,
      contentWidth: math.min(
        constraints.maxWidth,
        RankingMetrics.maxContentWidth,
      ),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final fits = metrics.contentHeight <= constraints.maxHeight;
    return SingleChildScrollView(
      physics: fits ? const NeverScrollableScrollPhysics() : null,
      clipBehavior: fits ? Clip.none : Clip.hardEdge,
      child: SizedBox(
        height: metrics.contentHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Largura toda: no tablet a quadra sai pela borda da tela, e não
            // pela da coluna.
            Positioned(
              left: 0,
              right: 0,
              top: metrics.pagerTop,
              height: metrics.pagerHeight,
              child: DuelStagePager(
                view: view,
                sport: sport,
                metrics: metrics,
                onPick: actions.onPick,
                onGoTo: actions.onGoTo,
                onLockedTap: actions.onLockedTap,
              ),
            ),
            _band(
              top: 0,
              height: DuelStageMetrics.tapTarget,
              gutter: _segmentsGutter,
              child: DuelSegments(
                segments: view.segments,
                centerY: metrics.density.segmentsCenter,
                onGoTo: actions.onGoTo,
              ),
            ),
            _band(
              top: metrics.density.titleTop,
              height: DuelStageMetrics.tapTarget,
              child: _header(),
            ),
            _band(
              top: metrics.footerTop,
              height: metrics.footerHeight,
              child: DuelFooter(
                footer: view.footer,
                canNavigate: view.games.length > 1,
                onBack: actions.onBack,
                onNext: actions.onNext,
                onFinish: actions.onFinish,
                onGoTo: actions.onGoTo,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Uma faixa da coluna central, na altura dela.
  Widget _band({
    required double top,
    required double height,
    required Widget child,
    double gutter = DuelStageMetrics.gutter,
  }) => Positioned(
    left: 0,
    right: 0,
    top: top,
    height: height,
    child: NexaContentWidth(
      maxWidth: RankingMetrics.maxContentWidth,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: child,
      ),
    ),
  );

  Widget _header({bool showTitle = true, bool showScope = true}) => DuelHeader(
    header: view.header,
    onOpenQueue: actions.onOpenQueue,
    onOpenRules: actions.onOpenRules,
    showTitle: showTitle,
    showScope: showScope,
  );

  /// Sem jogo: o recado já é o título. A lista só aparece se houver o que
  /// listar (uma categoria filtrada pode ter ficado vazia sozinha).
  Widget _empty() {
    final empty = view.emptyStage;
    return Stack(
      children: [
        if (empty != null)
          Positioned.fill(
            top: DuelStageMetrics.tapTarget,
            child: DuelStageEmpty(empty: empty),
          ),
        _band(
          top: 0,
          height: DuelStageMetrics.tapTarget,
          child: _header(
            showTitle: false,
            showScope: view.queueList.groups.isNotEmpty,
          ),
        ),
      ],
    );
  }
}
