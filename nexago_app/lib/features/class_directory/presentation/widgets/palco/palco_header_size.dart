import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/class_provider_palco.dart';
import 'palco_look.dart';
import 'palco_text.dart';

/// Altura do `PalcoSheetHeader` antes de ele existir: o encaixe do meio é
/// decidido antes de a folha ser montada.
///
/// Segue a conta dele, com o preço ao lado do título ou, sem espaço, embaixo.
/// Um teste compara as duas alturas.
double palcoHeaderHeight(
  BuildContext context, {
  required PalcoSummary summary,
  required ({String price, String unit})? priceFrom,
  required double width,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  final big = scaler.clamp(maxScaleFactor: PalcoLook.maxFixedTextScale);
  final title = TextSpan(
    text: summary.title,
    style: SumulaType.sora(19, line: 24, weight: _bold, spacing: -0.6),
  );
  final subtitle = TextSpan(
    text: summary.subtitle,
    style: SumulaType.sora(12, line: 18),
  );
  final dot = summary.subtitleIsLevel ? _dotRoom : 0.0;
  double left(double room) =>
      _heightOf(title, big, room) +
      (summary.subtitle.isEmpty
          ? 0
          : 2 + _heightOf(subtitle, scaler, room - dot));
  if (priceFrom == null) return math.max(_least, left(width));

  final kicker = TextSpan(
    text: 'A PARTIR DE',
    style: SumulaType.mono(10, line: 16, spacing: 0.3),
  );
  final cost = TextSpan(
    children: [
      TextSpan(
        text: priceFrom.price,
        style: SumulaType.sora(18, line: 24, weight: _bold, spacing: -0.6),
      ),
      TextSpan(
        text: priceFrom.unit,
        style: SumulaType.sora(12, line: 24, spacing: -0.2),
      ),
    ],
  );
  final price = math.max(
    _least,
    _heightOf(kicker, scaler, width) + _heightOf(cost, big, width - _chevron),
  );
  final room = width -
      _gap -
      math.max(
        palcoTextWidth(cost, big) + _chevron,
        palcoTextWidth(kicker, scaler),
      );
  final beside = palcoTextWidth(title, big) <= room &&
      palcoTextWidth(subtitle, scaler) <= (room - _dotRoom) * 1.7;
  return beside ? math.max(price, left(room)) : left(width) + 4 + price;
}

const FontWeight _bold = FontWeight.w800;
const double _least = 48;
const double _gap = 12;
const double _dotRoom = 12;
const double _chevron = 14;

double _heightOf(InlineSpan span, TextScaler scaler, double width) {
  final painter = TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout(maxWidth: math.max(0, width));
  final height = painter.height;
  painter.dispose();
  return height;
}
