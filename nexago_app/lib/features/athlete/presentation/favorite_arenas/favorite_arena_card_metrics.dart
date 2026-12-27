import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/favorite_arenas/favorite_arena_card_view.dart';
import 'favorite_arenas_style.dart';

/// Medidas dos textos de um cartão na largura e na escala de fonte atuais.
///
/// Os textos são desenhados uma vez, no tamanho do cartão aberto, e a faixa os
/// mostra reduzidos: assim eles crescem sem trocar de estilo no meio do
/// caminho. Medir antes evita que nome comprido, fonte grande ou tela estreita
/// passem por cima da etiqueta, do coração ou do preço.
class FavoriteArenaCardMetrics {
  factory FavoriteArenaCardMetrics(
    FavoriteArenaCardView view, {
    required TextScaler scaler,
    required double width,
  }) {
    // A hora já é enorme: cresce só um pouco com a fonte do sistema.
    final timeScaler = scaler.clamp(maxScaleFactor: 1.2);
    Size measure(
      String text,
      TextStyle style, {
      TextScaler? textScaler,
      double maxWidth = double.infinity,
    }) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScaler ?? scaler,
      )..layout(maxWidth: maxWidth);
      final size = painter.size;
      painter.dispose();
      return size;
    }

    final name = measure(view.name, FavoriteCardText.name);
    final metaHeight = measure('0', FavoriteCardText.rating).height;
    final sportsHeight = measure('A', FavoriteCardText.sports).height;
    final price = measure(view.price, FavoriteCardText.price);
    final time = measure(
      view.time ?? '',
      FavoriteCardText.time,
      textScaler: timeScaler,
    );
    final hint = measure(timeHint, FavoriteCardText.hint);
    final tagText = measure('Sem vaga', FavoriteCardText.tag);

    // Faixa: o nome para antes da etiqueta de horário.
    final closedTime = time * closedTimeScale;
    final tagHeight = math.max(
      36.0,
      math.max(closedTime.height, tagText.height) + 12,
    );
    final tagWidth = view.hasSlot
        ? closedTime.width + 24
        : view.isFull
            ? tagText.width + 24
            : 0.0;
    final closedNameWidth =
        width - 20 - (tagWidth == 0 ? 20 : tagWidth + 16 + 12);

    // Aberto: o nome cresce até onde o coração deixa; se nem no tamanho da
    // faixa couber numa linha, usa duas.
    final openNameWidth = width - 20 - 14 - 44 - 12;
    final fit = name.width == 0 ? 1.0 : openNameWidth / (name.width + 1);
    final nameScale = fit.clamp(closedNameScale, 1.0);
    final nameLines = fit < closedNameScale ? 2 : 1;
    final openNameHeight = name.height * nameScale * nameLines;
    final openMetaOffset = openNameHeight + 4;

    // Pé do cartão aberto, de baixo para cima: botões, hora (ou "sem vaga") na
    // linha do preço e, em cima, os esportes.
    final priceScale = view.hasSlot || view.isFull ? 0.75 : 1.0;
    final openPriceWidth = price.width * priceScale;
    final room = width - 40 - (price.width == 0 ? 0 : openPriceWidth + 12);
    var timeScale = 1.0;
    var showsTimeHint = false;
    if (view.hasSlot && time.width > 0) {
      final withHint = (room - hint.width - 14) / time.width;
      showsTimeHint = withHint >= 0.7;
      timeScale = (showsTimeHint ? withHint : room / time.width)
          .clamp(closedTimeScale, 1.0);
    }
    final fullHeight = view.isFull
        ? measure(view.fullLabel!, FavoriteCardText.full, maxWidth: room).height
        : 0.0;
    final openSportsBottom = view.hasSlot
        ? 80 + time.height * timeScale + 10
        : view.isFull
            ? 88 + fullHeight + 6
            : 92.0;

    return FavoriteArenaCardMetrics._(
      view: view,
      scaler: scaler,
      width: width,
      timeScaler: timeScaler,
      closedNameWidth: closedNameWidth,
      closedTextEnd:
          20 + math.min(closedNameWidth, name.width * closedNameScale),
      openNameWidth: openNameWidth,
      nameScale: nameScale,
      nameLines: nameLines,
      closedMetaOffset: name.height * closedNameScale + 2,
      openMetaOffset: openMetaOffset,
      headExtent: math.max(176, 20 + openMetaOffset + metaHeight + 90),
      tagWidth: tagWidth,
      tagHeight: tagHeight,
      closedTimeWidth: closedTime.width,
      closedTimeHeight: closedTime.height,
      openTimeHeight: time.height * timeScale,
      timeScale: timeScale,
      showsTimeHint: showsTimeHint,
      timeHintLeft: 20 + time.width * timeScale + 14,
      timeHintHeight: hint.height,
      priceScale: priceScale,
      fullLabelWidth: room,
      closedSportsWidth: width -
          40 -
          (price.width == 0 ? 0 : price.width * closedPriceScale + 12),
      openSportsWidth: view.hasSlot || view.isFull ? width - 40 : room,
      openSportsBottom: openSportsBottom,
      footExtent: math.max(240, (openSportsBottom + 2 * sportsHeight) / 0.75),
    );
  }

  const FavoriteArenaCardMetrics._({
    required FavoriteArenaCardView view,
    required TextScaler scaler,
    required this.width,
    required this.timeScaler,
    required this.closedNameWidth,
    required this.closedTextEnd,
    required this.openNameWidth,
    required this.nameScale,
    required this.nameLines,
    required this.closedMetaOffset,
    required this.openMetaOffset,
    required this.headExtent,
    required this.tagWidth,
    required this.tagHeight,
    required this.closedTimeWidth,
    required this.closedTimeHeight,
    required this.openTimeHeight,
    required this.timeScale,
    required this.showsTimeHint,
    required this.timeHintLeft,
    required this.timeHintHeight,
    required this.priceScale,
    required this.fullLabelWidth,
    required this.closedSportsWidth,
    required this.openSportsWidth,
    required this.openSportsBottom,
    required this.footExtent,
  })  : _view = view,
        _scaler = scaler;

  static const double closedNameScale = 0.7;
  static const double closedTimeScale = 0.35;
  static const double closedPriceScale = 0.6;
  static const String timeHint = 'próximo\nhorário';

  final FavoriteArenaCardView _view;
  final TextScaler _scaler;
  final double width;
  final TextScaler timeScaler;

  final double closedNameWidth;

  /// Onde o nome termina na faixa: até ali o véu fica cheio.
  final double closedTextEnd;
  final double openNameWidth;
  final double nameScale;
  final int nameLines;
  final double closedMetaOffset;
  final double openMetaOffset;
  final double headExtent;

  final double tagWidth;
  final double tagHeight;
  final double closedTimeWidth;
  final double closedTimeHeight;
  final double openTimeHeight;
  final double timeScale;
  final bool showsTimeHint;
  final double timeHintLeft;
  final double timeHintHeight;

  final double priceScale;
  final double fullLabelWidth;
  final double closedSportsWidth;
  final double openSportsWidth;
  final double openSportsBottom;
  final double footExtent;

  /// Ainda vale para este cartão? Os textos são comparados um a um porque a
  /// lista é refeita a cada build.
  bool isFor(
    FavoriteArenaCardView view, {
    required TextScaler scaler,
    required double width,
  }) =>
      this.width == width &&
      _scaler == scaler &&
      _view.name == view.name &&
      _view.price == view.price &&
      _view.time == view.time &&
      _view.fullLabel == view.fullLabel;
}
