import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import 'hub_motion.dart';
import 'hub_palette.dart';
import 'hub_text.dart';

const double _size = 19;
const double _gap = 5;
const double _padding = 5;

TextStyle _countStyle(Color color) => hubMono(12, FontWeight.w700, color);

double _pillWidth(BuildContext context, int count) => math.max(
      _size,
      hubTextWidth(
            context,
            '$count',
            _countStyle(context.themeColors.hubInk),
          ) +
          _padding * 2,
    );

/// Selo de contagem de uma aba. Fica na árvore mesmo sem número, para o pulo
/// de um bilhete que chega valer também no primeiro.
class HubBadge extends StatefulWidget {
  const HubBadge({
    super.key,
    required this.count,
    required this.landings,
    required this.selected,
  });

  final int count;
  final int landings;
  final bool selected;

  /// Espaço que o selo ocupa ao lado do nome; zero sem número.
  static double widthOf(BuildContext context, int count) =>
      count > 0 ? _gap + _pillWidth(context, count) : 0;

  @override
  State<HubBadge> createState() => _HubBadgeState();
}

class _HubBadgeState extends State<HubBadge>
    with SingleTickerProviderStateMixin {
  static const double _peak = 1.45;
  static const double _riseWeight = 35;

  static final _bounce = TweenSequence([
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: _peak),
      weight: _riseWeight,
    ),
    TweenSequenceItem(
      tween: Tween(begin: _peak, end: 1.0),
      weight: 100 - _riseWeight,
    ),
  ]).chain(CurveTween(curve: HubMotion.ease));

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: HubMotion.bounce);
  }

  @override
  void didUpdateWidget(HubBadge old) {
    super.didUpdateWidget(old);
    if (widget.landings != old.landings && !HubMotion.reduced(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.count <= 0) return const SizedBox.shrink();
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.only(left: _gap),
      child: ScaleTransition(
        scale: _controller.drive(_bounce),
        child: Container(
          width: _pillWidth(context, widget.count),
          height: _size,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            color: widget.selected ? AppColors.brand : colors.hubBadge,
          ),
          child: Text(
            '${widget.count}',
            maxLines: 1,
            softWrap: false,
            style: _countStyle(
              widget.selected ? colors.hubOnBrand : colors.hubInk,
            ),
          ),
        ),
      ),
    );
  }
}
