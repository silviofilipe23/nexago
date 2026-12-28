import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';

/// Onde a peça levantada e o menu de atalhos ficam na tela.
///
/// O menu prefere descer da peça; sem espaço, sobe. Se nem assim couber
/// inteiro, a peça se desloca o mínimo para os dois ficarem à vista. Em tela
/// baixa demais (celular deitado) o menu ganha: ele nunca sai da tela.
@immutable
class HubMosaicShortcutMenuLayout {
  const HubMosaicShortcutMenuLayout({
    required this.tile,
    required this.menu,
    required this.menuBelow,
    required this.alignedRight,
  });

  factory HubMosaicShortcutMenuLayout.resolve({
    required Size screen,
    required EdgeInsets safeArea,
    required Rect tile,
    required double menuHeight,
  }) {
    const gap = HubMosaicMetrics.shortcutMenuGap;
    const side = HubMosaicMetrics.screenH;
    final top = safeArea.top + _topMargin;
    final bottom = screen.height - math.max(safeArea.bottom, _bottomMargin);
    final height = math.min(menuHeight, math.max(0.0, bottom - top));

    final fitsBelow = tile.bottom + gap + height <= bottom;
    final fitsAbove = tile.top - gap - height >= top;
    final below = fitsBelow || !fitsAbove;

    final tileTop = below
        ? math.max(
            math.min(tile.top, bottom - height - gap - tile.height),
            top,
          )
        : math.max(
            math.min(tile.top, bottom - tile.height),
            top + height + gap,
          );
    final menuTop = below
        ? math.min(tileTop + tile.height + gap, bottom - height)
        : tileTop - gap - height;

    final width = math.min(
      HubMosaicMetrics.shortcutMenuWidth,
      screen.width - 2 * side,
    );
    // Peça mais larga que o menu alinha à esquerda, como as da coluna esquerda.
    final right = tile.width < width && tile.center.dx > screen.width / 2;
    final left = right ? tile.right - width : tile.left;

    return HubMosaicShortcutMenuLayout(
      tile: Offset(tile.left, tileTop) & tile.size,
      menu: Rect.fromLTWH(
        left.clamp(side, math.max(side, screen.width - side - width)),
        menuTop,
        width,
        height,
      ),
      menuBelow: below,
      alignedRight: right,
    );
  }

  static const double _topMargin = 13;
  static const double _bottomMargin = 16;

  final Rect tile;
  final Rect menu;
  final bool menuBelow;
  final bool alignedRight;

  /// De onde o menu brota: o canto dele que encosta na peça.
  Alignment get menuOrigin =>
      Alignment(alignedRight ? 0.7 : -0.7, menuBelow ? -1 : 1);

  /// Altura de uma linha: a do contrato, maior só com fonte bem ampliada.
  static double rowHeight(TextScaler scaler) => math.max(
        HubMosaicMetrics.shortcutRowHeight,
        scaler.scale(15) * 1.3 + 24,
      );
}
