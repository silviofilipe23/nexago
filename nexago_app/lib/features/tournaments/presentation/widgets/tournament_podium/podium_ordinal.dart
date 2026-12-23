import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';

/// "1º" com o "º" menor e erguido, como em placa de pódio.
class PodiumOrdinal extends StatelessWidget {
  const PodiumOrdinal({
    super.key,
    required this.number,
    required this.fontSize,
    required this.color,
  });

  static const double _markFactor = 0.5;
  static const double _markRaise = 0.19;
  static const double _markGap = 0.01;

  final String number;
  final double fontSize;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context).scale(fontSize);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(number, maxLines: 1, style: _style(fontSize)),
        SizedBox(width: scaled * _markGap),
        Transform.translate(
          offset: Offset(0, -scaled * _markRaise),
          child: Text('º', maxLines: 1, style: _style(fontSize * _markFactor)),
        ),
      ],
    );
  }

  TextStyle _style(double size) => AppTypography.soraRegular(
    fontSize: size,
    fontWeight: FontWeight.w800,
    color: color,
    height: 1,
  ).copyWith(leadingDistribution: TextLeadingDistribution.even);
}
