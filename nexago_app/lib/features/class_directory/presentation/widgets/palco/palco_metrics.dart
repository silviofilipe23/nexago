import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../athlete/presentation/jogar/widgets/jogar_scroll_motion.dart'
    show JogarHeaderMetrics;
import '../../../domain/class_provider_palco.dart' show PalcoSummary;
import '../imersiva/class_look.dart';
import 'palco_day_rail.dart' show PalcoDayRail;
import 'palco_header_size.dart';

/// Onde ficam a foto, o título, a cápsula e os dois encaixes da folha, a
/// partir da altura da tela, da área segura e da fonte.
///
/// A folha abre a [_halfRatio] da altura, mas sobe se a primeira turma não
/// couber inteira acima da doca, e nunca cobre o título. Quando nem assim a
/// régua e o começo da turma aparecem (celular deitado, tela pequena com fonte
/// muito grande), o encaixe do meio não existe: a folha já abre cheia, com o
/// local na cápsula.
@immutable
class PalcoMetrics {
  const PalcoMetrics._({
    required this.size,
    required this.margins,
    required this.backTop,
    required this.bottomInset,
    required this.scaler,
    required this.title,
    required this.sportsLine,
    required this.metaLine,
    required this.headerHeight,
    required this.railHeight,
    required this.halfTop,
    required this.pinRail,
  });

  /// [cardHeight] é a altura de um cartão de turma nesta fonte.
  factory PalcoMetrics.of(
    BuildContext context, {
    required Size size,
    required String name,
    required PalcoSummary summary,
    required ({String price, String unit})? priceFrom,
    required bool hasSports,
    required bool hasRail,
    required bool hasChips,
    required double cardHeight,
  }) {
    final padding = MediaQuery.paddingOf(context);
    final inset = NexaContentWidth.insetFor(size.width - padding.horizontal);
    final margins = EdgeInsets.only(
      left: padding.left + inset,
      right: padding.right + inset,
    );
    final contentScaler = MediaQuery.textScalerOf(context);
    final scaler = contentScaler.clamp(maxScaleFactor: maxTextScale);
    final backTop = math.max(padding.top, _edgeGap);
    final bottomInset = math.max(padding.bottom, _edgeGap);
    final title = PalcoTitle._measure(
      context,
      name: name,
      badge: summary.short,
      width: size.width - margins.horizontal,
    );
    final sportsLine = hasSports ? scaler.scale(sportsSize) * 18 / 13.5 : 0.0;
    final metaLine = scaler.scale(metaSize) * 16 / 11;

    // Medidas do conteúdo da folha nesta fonte; bastam para decidir o encaixe.
    double line(double size, double height) =>
        contentScaler.scale(size) * height / size;
    final header = palcoHeaderHeight(
      context,
      summary: summary,
      priceFrom: priceFrom,
      width: size.width - margins.horizontal - ClassLook.textInset * 2,
    );
    final double rail =
        (hasRail ? 24 + PalcoDayRail.height : 0) + (hasChips ? 54 : 0);
    final dockTop =
        size.height - bottomInset - 35 - line(14.5, 20) - line(12, 17);

    final block =
        title.height + (hasSports ? 3 + sportsLine : 0) + 5 + metaLine;
    final lowest = dockTop - 24 - (grabHeight + header + rail + cardHeight);
    final highest = backTop + backSize + 12 + block + _titleToSheet;
    final half = math.max(highest, math.min(size.height * _halfRatio, lowest));
    final fits = dockTop - half >= grabHeight + header + rail + _peek;
    return PalcoMetrics._(
      size: size,
      margins: margins,
      backTop: backTop,
      bottomInset: bottomInset,
      scaler: scaler,
      title: title,
      sportsLine: sportsLine,
      metaLine: metaLine,
      headerHeight: header,
      railHeight: rail,
      halfTop: fits ? half : null,
      pinRail: dockTop - (backTop + _fullOffset) - grabHeight - rail >=
          cardHeight * _pinRoom,
    );
  }

  final Size size;

  /// Laterais até a coluna de leitura (tablet, celular deitado).
  final EdgeInsets margins;
  final double backTop;

  /// Da doca ao pé da tela.
  final double bottomInset;

  /// Escala do texto sobre a foto, já com o teto: lá a altura é contada.
  final TextScaler scaler;
  final PalcoTitle title;
  final double sportsLine;
  final double metaLine;

  /// Altura do cabeçalho da folha ("9 vagas abertas" e o preço).
  final double headerHeight;

  /// Altura dos programas e da régua de dias, com os respiros.
  final double railHeight;

  /// Topo da folha no encaixe do meio; `null` quando ele não cabe.
  final double? halfTop;

  /// A régua fica presa. Em tela baixa ela tomaria o lugar das turmas: rola
  /// junto com o resto.
  final bool pinRail;

  static const double maxTextScale = JogarHeaderMetrics.maxTextScale;
  static const double backSize = 44;
  static const double capsuleHeight = 56;
  static const double sportsSize = 13.5;
  static const double metaSize = 11;

  /// Alça visível, do alto da folha ao começo do conteúdo.
  static const double grabHeight = 24;

  /// Folga do topo e do pé sem área segura.
  static const double _edgeGap = 12;
  static const double _halfRatio = 384 / 844;
  static const double _fullOffset = 60;
  static const double _titleToSheet = 26;

  /// Quanto da turma tem de aparecer para o encaixe do meio valer a pena.
  static const double _peek = 40;
  static const double _pinRoom = 0.9;

  /// A foto passa por baixo dos cantos arredondados da folha.
  static const double _photoOverlap = 28;

  double get fullTop => backTop + _fullOffset;
  double get travel => halfTop == null ? 0 : halfTop! - fullTop;

  double get photoHeight => (halfTop ?? fullTop) + _photoOverlap;

  double get metaTop => (halfTop ?? fullTop) - _titleToSheet - metaLine;
  double get sportsTop => metaTop - 5 - sportsLine;
  double get titleTop =>
      (sportsLine > 0 ? sportsTop - 3 : metaTop - 5) - title.height;

  /// Quanto o título sobe até o meio do voltar.
  double get titleTravel =>
      titleTop + title.height / 2 - (backTop + backSize / 2);

  /// Até onde o nome chega: o véu atrás dele acompanha.
  double get textRight => margins.left + ClassLook.textInset + title.width;

  double get badgeWidth => title.badgeWidth;

  /// A cápsula que a foto vira.
  Rect get capsule => Rect.fromLTRB(
        margins.left + 10,
        backTop - (capsuleHeight - backSize) / 2,
        size.width - margins.right - 10,
        backTop + (capsuleHeight + backSize) / 2,
      );

  /// A foto entre os dois encaixes; com [t] negativo (folha puxada para baixo)
  /// ela cresce junto.
  Rect photoAt(double t) {
    final open = Rect.fromLTWH(0, 0, size.width, photoHeight);
    final end = capsule;
    if (t >= 0) return Rect.lerp(open, end, t)!;
    return Rect.fromLTWH(
      0,
      0,
      size.width,
      photoHeight + (photoHeight - end.height) * -t,
    );
  }
}

/// Nome do local sobre a foto: 38 pontos numa linha; o mais comprido encolhe
/// um pouco e, daí, quebra em duas.
@immutable
class PalcoTitle {
  const PalcoTitle._({
    required this.size,
    required this.lines,
    required this.height,
    required this.joinsCapsule,
    required this.width,
    required this.badgeWidth,
  });

  factory PalcoTitle._measure(
    BuildContext context, {
    required String name,
    required String badge,
    required double width,
  }) {
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: PalcoMetrics.maxTextScale);
    double widthOf(String text, TextStyle style) =>
        _textWidth(TextSpan(text: text, style: style), scaler);
    final room = width - ClassLook.textInset * 2;
    final full = widthOf(name, style(largest));
    final fit = room / full;
    final oneLine = fit >= _smallest / largest;
    final size = oneLine ? largest * math.min(1.0, fit) : _wrapped;
    final line = scaler.scale(size) * 44 / 38;
    final badgeWidth = widthOf(badge, badgeStyle);
    final barRoom = width - capsuleLeft - capsuleRight - badgeWidth - badgeGap;
    return PalcoTitle._(
      size: size,
      lines: oneLine ? 1 : 2,
      height: line * (oneLine ? 1 : 2),
      joinsCapsule: oneLine && full * capsuleSize / largest <= barRoom,
      width: oneLine ? full * size / largest : room,
      badgeWidth: badgeWidth,
    );
  }

  final double size;
  final int lines;
  final double height;

  /// O próprio título encolhe até a cápsula. Falso quando ele não cabe lá: aí
  /// apaga, e a cápsula escreve o nome com reticências.
  final bool joinsCapsule;

  /// Largura do nome aberto e do resumo da cápsula.
  final double width;
  final double badgeWidth;

  static const double largest = 38;
  static const double _smallest = 28;
  static const double _wrapped = 30;
  static const double capsuleSize = 17.1;

  /// Onde o nome começa e onde o resumo termina na cápsula.
  static const double capsuleLeft = 72;
  static const double capsuleRight = 28;

  /// Bolinha do resumo e a folga até o nome.
  static const double badgeGap = 14 + 12;

  static TextStyle style(double size) => SumulaType.sora(
        size,
        line: size * 44 / 38,
        weight: FontWeight.w800,
        spacing: -1.5 * size / largest,
        color: AppColors.onSurface,
      );

  static final TextStyle badgeStyle = SumulaType.sora(
    13.5,
    line: 18,
    weight: FontWeight.w700,
    spacing: -0.2,
  );
}

double _textWidth(InlineSpan span, TextScaler scaler) {
  final painter = TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width.ceilToDouble();
}
