import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import 'class_ticket_look.dart';

/// O carimbo da presença, batido torto por cima da foto.
class ClassTicketStamp extends StatelessWidget {
  const ClassTicketStamp({super.key, required this.label, required this.date});

  /// "PRESENTE".
  final String label;
  final String date;

  static const Size _size = Size(146, 50);
  static const Color _ground = Color(0xCC04120B);
  static const Color _ink = Color(0xFF3BE08E);

  /// A batida: chega grande e solta, afunda e assenta.
  static final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 2, end: 0.93), weight: 55),
    TweenSequenceItem(tween: Tween(begin: 0.93, end: 1), weight: 45),
  ]);
  static final _tilt = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: -3, end: -10), weight: 55),
    TweenSequenceItem(tween: Tween(begin: -10, end: -8), weight: 45),
  ]);
  static const double _opaqueAt = 0.55;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: ClassTicketLook.motion(context, ClassTicketLook.flip),
    curve: ClassTicketLook.curve,
    builder: (context, t, child) => Opacity(
      opacity: math.min(1, t / _opaqueAt),
      child: Transform.rotate(
        angle: _tilt.transform(t) * math.pi / 180,
        child: Transform.scale(scale: _scale.transform(t), child: child),
      ),
    ),
    child: _mark(),
  );

  Widget _mark() => Container(
    width: _size.width,
    height: _size.height,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: _ground,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.win, width: 3),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppColors.win.withValues(alpha: 0.7)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: ClassTicketText.sora(
                19,
                weight: FontWeight.w800,
                color: _ink,
                spacing: 0.76,
                line: 21,
              ),
            ),
            Text(date, style: ClassTicketText.mono(10, color: _ink, line: 13)),
          ],
        ),
      ),
    ),
  );
}
