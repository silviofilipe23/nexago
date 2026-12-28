import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut_menu_layout.dart';

const _screen = Size(390, 844);
const _safe = EdgeInsets.only(top: 47, bottom: 34);
const _menu = 3 * HubMosaicMetrics.shortcutRowHeight;

HubMosaicShortcutMenuLayout _resolve(
  Rect tile, {
  Size screen = _screen,
  EdgeInsets safe = _safe,
  double menu = _menu,
}) =>
    HubMosaicShortcutMenuLayout.resolve(
      screen: screen,
      safeArea: safe,
      tile: tile,
      menuHeight: menu,
    );

void main() {
  test('com espaço embaixo, a peça fica onde está e o menu desce dela', () {
    const tile = Rect.fromLTWH(16, 104, 358, 212);
    final layout = _resolve(tile);

    expect(layout.tile, tile);
    expect(layout.menuBelow, isTrue);
    expect(layout.menu.top, tile.bottom + HubMosaicMetrics.shortcutMenuGap);
    expect(layout.menu.left, tile.left);
    expect(layout.menu.width, HubMosaicMetrics.shortcutMenuWidth);
  });

  test('sem espaço embaixo, o menu sobe', () {
    const tile = Rect.fromLTWH(16, 620, 173, 114);
    final layout = _resolve(tile);

    expect(layout.menuBelow, isFalse);
    expect(layout.tile, tile);
    expect(layout.menu.bottom, tile.top - HubMosaicMetrics.shortcutMenuGap);
  });

  test('peça da coluna direita alinha o menu pela direita', () {
    const tile = Rect.fromLTWH(201, 328, 173, 108);
    final layout = _resolve(tile);

    expect(layout.alignedRight, isTrue);
    expect(layout.menu.right, tile.right);
  });

  test('peça larga alinha à esquerda mesmo com o centro à direita (iPad)', () {
    const tile = Rect.fromLTWH(208, 100, 688, 212);
    final layout = _resolve(tile, screen: const Size(1024, 1366));

    expect(layout.alignedRight, isFalse);
    expect(layout.menu.left, tile.left);
  });

  test('peça escondida sob o cabeçalho desce até aparecer inteira', () {
    const tile = Rect.fromLTWH(16, -60, 173, 228);
    final layout = _resolve(tile);

    expect(layout.tile.top, greaterThanOrEqualTo(_safe.top));
    expect(layout.menu.top, greaterThan(layout.tile.bottom));
  });

  test('peça e menu nunca saem da área segura numa tela de celular', () {
    for (var top = -200.0; top < 844; top += 7) {
      for (final height in [64.0, 84.0, 116.0, 212.0, 228.0]) {
        final layout = _resolve(Rect.fromLTWH(16, top, 173, height));
        final reason = 'peça de $height em $top';
        for (final rect in [layout.tile, layout.menu]) {
          expect(rect.top, greaterThanOrEqualTo(_safe.top), reason: reason);
          expect(rect.bottom, lessThanOrEqualTo(844 - 34), reason: reason);
        }
        expect(layout.tile.overlaps(layout.menu), isFalse, reason: reason);
      }
    }
  });

  test('celular deitado: o menu continua inteiro na tela', () {
    final layout = _resolve(
      const Rect.fromLTWH(60, 80, 340, 228),
      screen: const Size(844, 390),
      safe: const EdgeInsets.only(bottom: 21),
    );
    expect(layout.menu.top, greaterThanOrEqualTo(0));
    expect(layout.menu.bottom, lessThanOrEqualTo(390 - 21));
    expect(layout.menu.height, _menu);
  });

  test('menu maior que a tela encolhe (e rola por dentro)', () {
    final layout = _resolve(
      const Rect.fromLTWH(60, 80, 340, 100),
      screen: const Size(844, 390),
      menu: 600,
    );
    expect(layout.menu.bottom, lessThanOrEqualTo(390));
    expect(layout.menu.height, lessThan(390));
  });

  test('a linha cresce só com a fonte bem ampliada', () {
    expect(
      HubMosaicShortcutMenuLayout.rowHeight(TextScaler.noScaling),
      HubMosaicMetrics.shortcutRowHeight,
    );
    expect(
      HubMosaicShortcutMenuLayout.rowHeight(const TextScaler.linear(3)),
      greaterThan(HubMosaicMetrics.shortcutRowHeight),
    );
  });
}
