import 'package:flutter/material.dart';

/// Número que rola como um contador mecânico quando muda. Na primeira vez
/// aparece parado.
class ClubSessionRollingNumber extends StatelessWidget {
  const ClubSessionRollingNumber({
    super.key,
    required this.value,
    required this.height,
    required this.style,
    this.textScaler,
  });

  static const Duration _duration = Duration(milliseconds: 720);

  /// Passa um pouco do número e volta.
  static const Curve _curve = Cubic(0.3, 1.3, 0.4, 1);

  final int value;
  final double height;
  final TextStyle style;
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.toDouble()),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : _duration,
        curve: _curve,
        builder: (context, shown, _) {
          final low = shown.floor();
          final turn = shown - low;
          Widget digit(int number, double offset) => Transform.translate(
                offset: Offset(0, offset * height),
                child: Text(
                  number < 0 ? '' : '$number',
                  maxLines: 1,
                  softWrap: false,
                  textScaler: textScaler,
                  style: style,
                ),
              );
          return ClipRect(
            child: SizedBox(
              height: height,
              child: Stack(
                alignment: Alignment.centerRight,
                children: [
                  digit(low, -turn),
                  if (turn > 0) digit(low + 1, 1 - turn),
                ],
              ),
            ),
          );
        },
      );
}
