import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'album_grid_motion.dart';

/// Rola o mínimo para o bloco aberto aparecer inteiro entre a barra do topo
/// ([topInset]) e a base ([bottomInset]); se ele for maior que esse vão, o
/// título dele fica logo abaixo da barra.
///
/// Chamar depois do quadro em que o bloco abriu (`addPostFrameCallback`).
/// Vindo da busca, a linha pode ainda não existir na lista preguiçosa: aí a
/// lista é percorrida, uma tela por quadro, até ela aparecer.
///
/// [isStillWanted] é conferido a cada quadro: se a pessoa trocou de categoria
/// ou o bloco fechou, a rolagem já é de outra tela e não se mexe mais nela.
Future<void> revealAlbumTile({
  required ScrollController controller,
  required GlobalKey tileKey,
  required bool Function() isStillWanted,
  double topInset = 0,
  double bottomInset = 0,
  bool animate = true,
}) async {
  await _mountTile(controller, tileKey, isStillWanted);
  if (!isStillWanted()) return;
  final target = _targetOffset(controller, tileKey, topInset, bottomInset);
  if (target == null) return;
  if (!animate) {
    controller.jumpTo(target);
    return;
  }
  await controller.animateTo(
    target,
    duration: AlbumGridMotion.toggle,
    curve: AlbumGridMotion.curve,
  );
}

const double _topGap = 12;
const double _bottomGap = 28;

Future<void> _mountTile(
  ScrollController controller,
  GlobalKey tileKey,
  bool Function() isStillWanted,
) async {
  if (tileKey.currentContext != null || !controller.hasClients) return;
  controller.jumpTo(0);
  await WidgetsBinding.instance.endOfFrame;
  while (isStillWanted() &&
      tileKey.currentContext == null &&
      controller.hasClients) {
    final position = controller.position;
    if (position.pixels >= position.maxScrollExtent) return;
    controller.jumpTo(
      math.min(
        position.pixels + position.viewportDimension,
        position.maxScrollExtent,
      ),
    );
    await WidgetsBinding.instance.endOfFrame;
  }
}

/// Nulo quando não há o que rolar.
double? _targetOffset(
  ScrollController controller,
  GlobalKey tileKey,
  double topInset,
  double bottomInset,
) {
  final box = tileKey.currentContext?.findRenderObject();
  if (box is! RenderBox || !controller.hasClients) return null;
  final viewport = RenderAbstractViewport.maybeOf(box);
  if (viewport == null) return null;

  final position = controller.position;
  final leading = viewport.getOffsetToReveal(box, 0).offset;
  final highest = leading - topInset - _topGap;
  final lowest =
      leading +
      box.size.height +
      _bottomGap +
      bottomInset -
      position.viewportDimension;
  final now = position.pixels;
  final wanted = now > highest
      ? highest
      : (now < lowest ? math.min(highest, lowest) : now);
  final target = wanted.clamp(
    position.minScrollExtent,
    position.maxScrollExtent,
  );
  return target == now ? null : target;
}
