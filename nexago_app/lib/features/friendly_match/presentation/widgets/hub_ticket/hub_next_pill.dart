import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import 'hub_glass.dart';
import 'hub_metrics.dart';
import 'hub_palette.dart';
import 'hub_text.dart';

/// "5 esperam você": leva ao próximo item da fila.
class HubNextPill extends StatelessWidget {
  const HubNextPill({
    super.key,
    required this.count,
    required this.onTap,
    this.tuck = 0,
  });

  final int count;
  final VoidCallback onTap;

  /// Quanto o texto se recolheu, de 0 (inteiro) a 1 (só a bola).
  final double tuck;

  static const double _ball = 28;
  static const double _ballPadding = 8;
  static const double _gap = 9;
  static const double _end = 16;
  static const double _tuckedEnd = 8;

  static String _text(int count) => count == 1 ? 'espera você' : 'esperam você';

  static TextStyle _textStyle(BuildContext context) => hubSora(
        14,
        FontWeight.w600,
        context.themeColors.hubInk,
        spacing: -0.3,
        line: 18,
      );

  static TextStyle _countStyle(BuildContext context) =>
      hubMono(14, FontWeight.w800, context.themeColors.hubOnBrand);

  static double _ballWidth(BuildContext context, int count) => math.max(
        _ball,
        hubTextWidth(context, '$count', _countStyle(context)) +
            _ballPadding * 2,
      );

  /// Largura com o texto inteiro.
  static double widthOf(BuildContext context, int count) =>
      _ballPadding +
      _ballWidth(context, count) +
      _gap +
      hubTextWidth(context, _text(count), _textStyle(context)) +
      _end;

  String get _semanticLabel => count == 1
      ? '1 item espera você. Ir até ele'
      : '$count itens esperam você. Ir ao próximo';

  @override
  Widget build(BuildContext context) => Semantics(
        key: const Key('hub-next'),
        container: true,
        button: true,
        label: _semanticLabel,
        onTap: onTap,
        excludeSemantics: true,
        child: HubPressable(
          onTap: onTap,
          child: SizedBox(
            height: HubMetrics.control,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: _ballPadding),
                _countBall(context),
                _words(context),
                SizedBox(width: _end + (_tuckedEnd - _end) * tuck),
              ],
            ),
          ),
        ),
      );

  Widget _countBall(BuildContext context) => Container(
        width: _ballWidth(context, count),
        height: _ball,
        alignment: Alignment.center,
        decoration: const ShapeDecoration(
          shape: StadiumBorder(),
          color: AppColors.brand,
        ),
        child: Text('$count', maxLines: 1, style: _countStyle(context)),
      );

  Widget _words(BuildContext context) => ClipRect(
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1 - tuck,
          child: Opacity(
            opacity: 1 - tuck,
            child: Padding(
              padding: const EdgeInsets.only(left: _gap),
              child:
                  Text(_text(count), maxLines: 1, style: _textStyle(context)),
            ),
          ),
        ),
      );
}
