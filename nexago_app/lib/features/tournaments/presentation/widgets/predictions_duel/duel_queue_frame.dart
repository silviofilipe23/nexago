import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import '../predictions_ranking/ranking_sheet_frame.dart';
import '../tournament_poster/poster_atoms.dart';

/// Moldura da lista de jogos abertos. Difere de `RankingSheetFrame` em duas
/// coisas: a fileira de filtros fica presa sob o título e sangra até a borda,
/// e a ação do pé pode ser a laranja.
class DuelQueueFrame extends StatelessWidget {
  const DuelQueueFrame({
    super.key,
    required this.heading,
    required this.filters,
    required this.body,
    required this.action,
  });

  /// 740 de 844 no protótipo.
  static const double _maxHeightFactor = 740 / 844;
  static const double _maxTextScale = 1.3;

  final Widget heading;

  /// Nulo quando não há o que filtrar.
  final Widget? filters;

  /// Rola por conta própria.
  final Widget body;
  final Widget action;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: _maxTextScale,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * _maxHeightFactor,
      ),
      child: Material(
        color: RankingPalette.raised,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(RankingMetrics.sheetCorner),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const RankingSheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                RankingMetrics.gutter,
                AppSpacing.xs,
                RankingMetrics.gutter,
                6,
              ),
              child: Row(
                spacing: AppSpacing.md,
                children: [
                  Expanded(child: heading),
                  const _CloseButton(),
                ],
              ),
            ),
            ?filters,
            Flexible(child: _KeepsTallest(child: body)),
            action,
          ],
        ),
      ),
    ),
  );
}

/// A ação do pé: laranja enquanto falta palpite, clara depois.
class DuelQueueAction extends StatelessWidget {
  const DuelQueueAction({
    super.key,
    required this.label,
    required this.isPrimary,
    required this.onTap,
  });

  static const double _height = 52;
  static const double _bottomGap = 20;
  static const double _insetGap = 4;

  final String label;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: RankingPalette.hairline)),
    ),
    padding: EdgeInsets.fromLTRB(
      RankingMetrics.gutter,
      AppSpacing.md,
      RankingMetrics.gutter,
      math.max(
        _bottomGap,
        MediaQuery.viewPaddingOf(context).bottom + _insetGap,
      ),
    ),
    child: Semantics(
      container: true,
      child: PosterPressable(
        semanticLabel: label,
        onTap: onTap,
        child: Container(
          height: _height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          decoration: BoxDecoration(
            color: isPrimary ? RankingPalette.action : RankingPalette.contrast,
            borderRadius: AppRadii.pillAll,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: rankingRowText(
              size: 16,
              line: 20,
              weight: FontWeight.w700,
              color: RankingPalette.onContrast,
            ),
          ),
        ),
      ),
    ),
  );
}

class _CloseButton extends StatelessWidget {
  const _CloseButton();

  static const double _size = 44;
  static const double _iconSize = 22;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: PosterPressable(
      semanticLabel: 'Fechar',
      onTap: () => closeRankingSheet(context),
      child: Container(
        width: _size,
        height: _size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: RankingPalette.pill,
        ),
        child: const Icon(
          Icons.close_rounded,
          size: _iconSize,
          color: RankingPalette.ink,
        ),
      ),
    ),
  );
}

/// Não encolhe depois de aberta: ao filtrar, a lista fica mais curta e os
/// filtros desceriam debaixo do dedo.
class _KeepsTallest extends SingleChildRenderObjectWidget {
  const _KeepsTallest({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeepsTallest();
}

class _RenderKeepsTallest extends RenderProxyBox {
  double _tallest = 0;
  double _width = 0;

  @override
  void performLayout() {
    if (_width != constraints.maxWidth) {
      _width = constraints.maxWidth;
      _tallest = 0;
    }
    final floor = _tallest.clamp(constraints.minHeight, constraints.maxHeight);
    final child = this.child!
      ..layout(constraints.copyWith(minHeight: floor), parentUsesSize: true);
    size = child.size;
    _tallest = math.max(_tallest, size.height);
  }
}
