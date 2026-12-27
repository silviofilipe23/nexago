import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Medidas da pilha de favoritas (desenho "Carteira", quadro 390 × 844).
abstract final class FavoritePileMetrics {
  /// Do fim da área segura ao primeiro cartão, com o título grande.
  static const double closedHeaderExtent = 106;

  /// O mesmo com o título encolhido ao lado do voltar.
  static const double openHeaderExtent = 60;

  static const double gap = 12;

  /// Faixa mínima de cada arena: pilha fechada e pé com um cartão aberto.
  static const double minClosedStrip = 92;
  static const double minOpenStrip = 56;

  /// Quanto o cartão continua por baixo do seguinte, no pé.
  static const double tail = 160;

  /// Altura do cartão da frente com a pilha fechada, de cinco em diante.
  static const double frontHeight = 190;

  /// Espaço tracejado de "Buscar arenas", com uma favorita só.
  static const double searchHeight = 92;

  static const double openHeightMin = 320;
  static const double openHeightMax = 404;

  /// Folga embaixo quando o aparelho não tem indicador de início.
  static const double minFootInset = 16;

  /// Altura útil da pilha fechada no quadro do desenho.
  static const double _referenceClosedExtent = 650;

  /// Altura útil com um cartão aberto no quadro do desenho.
  static const double _referenceOpenExtent = 696;
}

/// A janela em que a pilha se arruma.
@immutable
class FavoritePileViewport {
  const FavoritePileViewport({
    required this.height,
    required this.topInset,
    required this.bottomInset,
    this.footLift = 0,
    this.textGrowth = 1,
  });

  final double height;
  final double topInset;
  final double bottomInset;

  /// Quanto o pé sobe para o aviso de "Desfazer" caber embaixo.
  final double footLift;

  /// Quanto a fonte do sistema aumenta o texto (nunca abaixo de 1): as faixas
  /// crescem junto para nome e nota continuarem inteiros.
  final double textGrowth;

  double get closedTop => topInset + FavoritePileMetrics.closedHeaderExtent;
  double get openTop => topInset + FavoritePileMetrics.openHeaderExtent;

  /// Onde a pilha termina sem aviso na tela.
  double get restingFoot =>
      height - math.max(bottomInset, FavoritePileMetrics.minFootInset);

  double get foot => restingFoot - footLift;

  /// A mesma janela, a menos do aviso: muda com animação, não de uma vez.
  bool sameFrameAs(FavoritePileViewport other) =>
      height == other.height &&
      topInset == other.topInset &&
      bottomInset == other.bottomInset &&
      textGrowth == other.textGrowth;

  @override
  bool operator ==(Object other) =>
      other is FavoritePileViewport &&
      sameFrameAs(other) &&
      footLift == other.footLift;

  @override
  int get hashCode =>
      Object.hash(height, topInset, bottomInset, footLift, textGrowth);
}

/// Onde um cartão está: em repouso (no layout) ou no meio do movimento.
@immutable
class FavoritePilePose {
  const FavoritePilePose({
    required this.y,
    required this.height,
    this.openness = 0,
    this.compactness = 0,
    this.scale = 1,
    this.x = 0,
  });

  final double y;
  final double height;

  /// 0 = faixa na pilha, 1 = cartão aberto.
  final double openness;

  /// 0 = faixa folgada, 1 = faixa mínima do pé (texto sobe, esportes somem).
  final double compactness;

  /// Os de trás são um pouco mais estreitos.
  final double scale;
  final double x;

  FavoritePilePose copyWith({double? y, double? x}) => FavoritePilePose(
        y: y ?? this.y,
        height: height,
        openness: openness,
        compactness: compactness,
        scale: scale,
        x: x ?? this.x,
      );

  static FavoritePilePose lerp(
    FavoritePilePose a,
    FavoritePilePose b,
    double t,
  ) {
    double mix(double from, double to) => from + (to - from) * t;
    return FavoritePilePose(
      y: mix(a.y, b.y),
      height: mix(a.height, b.height),
      openness: mix(a.openness, b.openness),
      compactness: mix(a.compactness, b.compactness),
      scale: mix(a.scale, b.scale),
      x: mix(a.x, b.x),
    );
  }
}

/// A pilha arrumada: pose de repouso de cada arena e altura do conjunto.
@immutable
class FavoritePileLayout {
  const FavoritePileLayout({
    required this.poses,
    required this.strips,
    required this.openId,
    required this.contentHeight,
    required this.scrolls,
    this.searchTop,
  });

  final Map<String, FavoritePilePose> poses;

  /// Altura à vista de cada cartão (o resto fica sob o seguinte).
  final Map<String, double> strips;

  /// O cartão aberto, já validado contra a lista. Nulo com a pilha fechada.
  final String? openId;
  final double contentHeight;

  /// Não coube com as faixas no mínimo: o conjunto rola.
  final bool scrolls;

  /// Topo do espaço "Buscar arenas"; só com uma favorita.
  final double? searchTop;
}

/// Arruma as favoritas [ids] na [viewport], com [openId] aberto ou, se nulo ou
/// fora da lista, com a pilha fechada. Uma favorita só fica sempre aberta.
FavoritePileLayout layoutFavoritePile({
  required List<String> ids,
  required String? openId,
  required FavoritePileViewport viewport,
}) {
  if (ids.isEmpty) {
    return FavoritePileLayout(
      poses: const {},
      strips: const {},
      openId: null,
      contentHeight: viewport.height,
      scrolls: false,
    );
  }
  final open = ids.length == 1
      ? ids.single
      : (openId != null && ids.contains(openId) ? openId : null);
  return open == null
      ? _closedPile(ids, viewport)
      : _openPile(ids, open, viewport);
}

/// Faixa mínima com o texto do sistema em [textGrowth]: respiros fixos mais as
/// duas linhas (nome e nota).
double _minStrip(double base, double textGrowth) =>
    (base + 44 * (textGrowth - 1)).ceilToDouble();

/// Os de trás estreitam até o sexto; numa pilha longa os demais ficam iguais.
double _depthScale(double step, int depth) => 1 - step * math.min(depth, 5);

FavoritePileLayout _closedPile(List<String> ids, FavoritePileViewport v) {
  final n = ids.length;
  final minStrip = _minStrip(FavoritePileMetrics.minClosedStrip, v.textGrowth);
  final ratio = (v.restingFoot - v.closedTop) /
      FavoritePileMetrics._referenceClosedExtent;
  final front = switch (n) {
    2 => math.max(FavoritePileMetrics.frontHeight, 410 * ratio),
    3 => math.max(FavoritePileMetrics.frontHeight, 300 * ratio),
    4 => math.max(FavoritePileMetrics.frontHeight, 232 * ratio),
    _ => FavoritePileMetrics.frontHeight,
  };
  final strip = math.max(
    minStrip,
    ((v.foot - v.closedTop - front) / (n - 1)).floorToDouble(),
  );
  return _result(
    viewport: v,
    openId: null,
    bottom: v.closedTop + strip * (n - 1) + front,
    poses: {
      for (final (i, id) in ids.indexed)
        id: FavoritePilePose(
          y: v.closedTop + strip * i,
          height: front,
          scale: _depthScale(0.009, n - 1 - i),
        ),
    },
    strips: {
      for (final (i, id) in ids.indexed) id: i == n - 1 ? front : strip,
    },
  );
}

FavoritePileLayout _openPile(
  List<String> ids,
  String openId,
  FavoritePileViewport v,
) {
  final available = v.foot - v.openTop;
  final minOpen = ((v.restingFoot - v.openTop) *
              FavoritePileMetrics.openHeightMax /
              FavoritePileMetrics._referenceOpenExtent)
          .roundToDouble()
          .clamp(
            FavoritePileMetrics.openHeightMin,
            FavoritePileMetrics.openHeightMax,
          ) +
      150 * (v.textGrowth - 1);

  final others = ids.length - 1;
  if (others == 0) {
    final height = math.max(
      minOpen,
      available - FavoritePileMetrics.gap - FavoritePileMetrics.searchHeight,
    );
    final searchTop = v.openTop + height + FavoritePileMetrics.gap;
    return _result(
      viewport: v,
      openId: openId,
      bottom: searchTop + FavoritePileMetrics.searchHeight,
      searchTop: searchTop,
      poses: {
        openId: FavoritePilePose(y: v.openTop, height: height, openness: 1),
      },
      strips: {openId: height},
    );
  }

  final minStrip = _minStrip(FavoritePileMetrics.minOpenStrip, v.textGrowth);
  final maxStrip = _minStrip(FavoritePileMetrics.minClosedStrip, v.textGrowth);
  final strip = ((available - FavoritePileMetrics.gap - minOpen) / others)
      .floorToDouble()
      .clamp(minStrip, maxStrip);
  final height = math.max(
    minOpen,
    available - FavoritePileMetrics.gap - strip * others,
  );
  final first = v.openTop + height + FavoritePileMetrics.gap;
  final compactness = (maxStrip - strip) / (maxStrip - minStrip);

  final poses = <String, FavoritePilePose>{};
  final strips = <String, double>{};
  var k = 0;
  for (final id in ids) {
    if (id == openId) {
      poses[id] = FavoritePilePose(y: v.openTop, height: height, openness: 1);
      strips[id] = height;
      continue;
    }
    poses[id] = FavoritePilePose(
      y: first + strip * k,
      height: strip + FavoritePileMetrics.tail,
      compactness: compactness,
      scale: _depthScale(0.007, others - 1 - k),
    );
    strips[id] = strip;
    k++;
  }
  return _result(
    viewport: v,
    openId: openId,
    bottom: first + strip * others,
    poses: poses,
    strips: strips,
  );
}

FavoritePileLayout _result({
  required FavoritePileViewport viewport,
  required String? openId,
  required double bottom,
  required Map<String, FavoritePilePose> poses,
  required Map<String, double> strips,
  double? searchTop,
}) {
  final contentHeight = bottom + viewport.height - viewport.foot;
  return FavoritePileLayout(
    poses: poses,
    strips: strips,
    openId: openId,
    contentHeight: contentHeight,
    scrolls: contentHeight > viewport.height + 0.5,
    searchTop: searchTop,
  );
}

/// Rolagem em que a pilha [closed] volta a mostrar a faixa de [id], partindo
/// de onde ela estava ([previous]). Com o que não rola, sempre 0.
double favoritePileRevealOffset({
  required FavoritePileLayout closed,
  required String? id,
  required FavoritePileViewport viewport,
  required double previous,
}) {
  if (!closed.scrolls) return 0;
  final max = closed.contentHeight - viewport.height;
  var offset = previous.clamp(0.0, max);
  final pose = closed.poses[id];
  if (pose != null) {
    final lowest = pose.y + closed.strips[id]! - viewport.foot;
    final highest = pose.y - viewport.openTop;
    if (offset > highest) offset = highest;
    if (offset < lowest) offset = lowest;
  }
  return offset.clamp(0.0, max);
}
