import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import 'palco_look.dart';
import 'palco_seat_ring.dart';

/// Medidas e letras do cartão de turma numa escala de texto.
class PalcoClassType {
  PalcoClassType(TextScaler scaler)
      : body = scaler.clamp(maxScaleFactor: _maxBody),
        name = scaler.clamp(maxScaleFactor: _maxName),
        big = scaler.clamp(maxScaleFactor: PalcoLook.maxFixedTextScale),
        stacked = scaler.scale(_nameSize) / _nameSize > _roomy;

  /// Texto corrido (nível, professor, contagem).
  final TextScaler body;

  /// O nome da turma: para um pouco antes, senão "Intermediário A" não cabe
  /// numa linha em 320.
  final TextScaler name;

  /// O horário, já grande no desenho.
  final TextScaler big;

  /// Nome e professor embaixo do anel, na largura toda.
  final bool stacked;

  static const double _maxBody = 2;
  static const double _maxName = 1.7;
  static const double _roomy = 1.35;
  static const double _nameSize = 15.5;

  static const double _least = 146;
  static const double top = 17;
  static const double ringTop = 21;
  static const double avatar = 28;
  static const double _bottom = 8;
  static const double stackedBottom = 14;

  static double _line(TextScaler scaler, double size, double line) =>
      scaler.scale(size) * line / size;

  double get height {
    final tagAndHour = top + _line(body, 10.5, 18) + 4 + _line(big, 30, 34);
    final ring = ringTop + PalcoSeatRing.full + 2 + _line(body, 11, 16);
    final nameLine = _line(name, _nameSize, 22);
    final who = _line(body, 12.5, 18);
    if (!stacked) {
      final text = tagAndHour + 7 + nameLine + 8 + math.max(avatar, who);
      return math.max(_least, math.max(text, ring) + _bottom).ceilToDouble();
    }
    final head = math.max(tagAndHour + _line(body, 13, 18), ring);
    final rest = 8 + 2 * nameLine + 8 + math.max(avatar, 2 * who);
    return (head + rest + stackedBottom).ceilToDouble();
  }

  static TextStyle hourStyle(Color color) => SumulaType.sora(
        30,
        line: 34,
        weight: FontWeight.w800,
        spacing: -1.2,
        color: color,
      );
  static TextStyle endStyle(Color color) =>
      SumulaType.sora(13, line: 18, spacing: -0.2, color: color);
  static TextStyle nameStyle(Color color) => SumulaType.sora(
        _nameSize,
        line: 22,
        weight: FontWeight.w700,
        spacing: -0.4,
        color: color,
      );
  static TextStyle whoStyle(Color color) =>
      SumulaType.sora(12.5, line: 18, spacing: -0.1, color: color);
}
