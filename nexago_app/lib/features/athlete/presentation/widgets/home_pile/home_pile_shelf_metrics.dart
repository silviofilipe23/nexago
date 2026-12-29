import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Medidas do pé da Início: a prateleira (recolhida e aberta) e a doca, da
/// base da tela para cima.
@immutable
class HomePileShelfMetrics {
  const HomePileShelfMetrics._({
    required this.dockExtent,
    required this.peekHeight,
    required this.tileHeight,
    required this.tileWidth,
    required this.viewportWidth,
  });

  /// [height] e [width] são a área da página; [clearance], o que a barra de
  /// abas cobre (`HubMosaicDockClearance`).
  factory HomePileShelfMetrics.of(
    BuildContext context, {
    required double width,
    required double height,
    required double clearance,
  }) {
    final scaler = scalerOf(context);
    final top = MediaQuery.paddingOf(context).top;
    final dock = dockExtentOf(context, clearance: clearance);
    final growth = (scaler.scale(14) / 14).clamp(1.0, _maxTileGrowth);
    final fixed = tilesTop + tilesBottomGap + dock;
    // Aberta, a prateleira para abaixo do topo da página; em tela baixa ela
    // pode cobri-lo antes de espremer os cartões.
    final roomBelowTopBar = height - top - _topBarHeight - fixed;
    final roomBelowInset = height - top - _topGap - fixed;
    final tile = roomBelowTopBar >= minTileHeight
        ? math.min(_tileHeight * growth, roomBelowTopBar)
        : roomBelowInset.clamp(_smallestTileHeight, minTileHeight);
    return HomePileShelfMetrics._(
      dockExtent: dock,
      peekHeight: _peekHeight(scaler),
      tileHeight: tile,
      tileWidth: math.min(_tileWidth * growth, width - 2 * _tilePeek),
      viewportWidth: width,
    );
  }

  static const double _tileWidth = 236;
  static const double _tileHeight = 322;
  static const double _maxTileGrowth = 1.15;

  /// Altura para a qual os cartões são desenhados; abaixo dela encolhem
  /// inteiros.
  static const double minTileHeight = 196;
  static const double _smallestTileHeight = 96;

  /// O próximo cartão sempre aparece um pouco: é o que diz que há mais.
  static const double _tilePeek = 30;

  static const double sideInset = 16;
  static const double tileGap = 10;
  static const double moreTileWidth = 92;
  static const double chipHeight = 44;
  static const double chipsTop = 18;
  static const double tilesTop = chipsTop + chipHeight + 12;
  static const double tilesBottomGap = 11;

  static const double _peekTop = 14;
  static const double _peekBottomGap = 8;
  static const double _dockHeight = 60;
  static const double _dockGap = 8;
  static const double _topBarHeight = 64;
  static const double _topGap = 8;

  /// Fonte do sistema acima disto não cabe num pé de tela fixo.
  static const double maxTextScale = 1.5;

  static TextScaler scalerOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: maxTextScale);

  /// Só a doca, da base da tela ao topo dela.
  static double dockExtentOf(
    BuildContext context, {
    required double clearance,
  }) => dockBottom(clearance) + dockHeightOf(context);

  /// Da base da tela ao pé da doca.
  static double dockBottom(double clearance) => clearance + _dockGap;

  static double dockHeightOf(BuildContext context) =>
      math.max(_dockHeight, 42 + scalerOf(context).scale(11.5) * 1.5);

  /// Quanto a prateleira recolhida e a doca ocupam a partir da base da tela:
  /// é onde a pilha tem que terminar. [hasShelf] vem de
  /// `homePileShelfHasContentProvider`.
  static double restingExtentOf(
    BuildContext context, {
    required double clearance,
    required bool hasShelf,
  }) =>
      dockExtentOf(context, clearance: clearance) +
      (hasShelf ? _peekHeight(scalerOf(context)) : 0);

  static double peekLineHeight(TextScaler scaler) =>
      math.max(48, scaler.scale(12) * 1.34 + scaler.scale(15) * 1.34 + 6);

  static double _peekHeight(TextScaler scaler) =>
      _peekTop + peekLineHeight(scaler) + _peekBottomGap;

  static double get peekTop => _peekTop;

  final double dockExtent;
  final double peekHeight;
  final double tileHeight;
  final double tileWidth;
  final double viewportWidth;

  double get restingExtent => dockExtent + peekHeight;
  double get openExtent => tilesTop + tileHeight + tilesBottomGap + dockExtent;

  /// Quanto a folha anda entre os dois encaixes.
  double get travel => openExtent - restingExtent;
}
