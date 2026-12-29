import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import 'not_going_glyph.dart';
import 'not_going_look.dart';

/// As quatro teclas de motivo. O papel do recado marca a escolhida e desliza
/// para a próxima.
class NotGoingReasons extends StatelessWidget {
  const NotGoingReasons({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final tiles = _tiles(context, constraints.maxWidth);
      final index = kNotGoingReasons.indexWhere((r) => r.$1 == selected);
      return SizedBox(
        height: tiles.last.bottom,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final tile in tiles)
              Positioned.fromRect(rect: tile, child: const _TileBack()),
            AnimatedPositioned.fromRect(
              rect: tiles[math.max(index, 0)],
              duration: NotGoingLook.motion(context, NotGoingLook.swap),
              curve: ClassTicketLook.curve,
              child: const _Thumb(),
            ),
            for (final (i, (id, label)) in kNotGoingReasons.indexed)
              Positioned.fromRect(
                rect: tiles[i],
                child: SumulaPressable(
                  key: Key('training-not-going-reason-$id'),
                  label: label,
                  selected: id == selected,
                  radius: NotGoingLook.tileRadius,
                  onTap: () => onSelect(id),
                  child: _TileFace(
                    glyph: NotGoingGlyph.ofReason(id),
                    label: label,
                    isSelected: id == selected,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  /// A largura de cada tecla no desenho, na proporção do seu rótulo.
  static const _weights = [84.0, 106.0, 78.0, 72.0];
  static const double _gap = 6;

  /// Tudo na tecla menos o rótulo, e a linha dele.
  static const double _tileChrome = 46;
  static const double _labelLine = 18;

  /// Lado a lado ou, com fonte grande, duas a duas.
  List<Rect> _tiles(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final height = math.max(
      NotGoingLook.tileHeight,
      _tileChrome + _labelLine * scale,
    );
    if (ClassTicketLook.isLargeText(context)) {
      final half = (width - _gap) / 2;
      return [
        for (var i = 0; i < kNotGoingReasons.length; i++)
          Rect.fromLTWH(
            i.isEven ? 0 : half + _gap,
            (i ~/ 2) * (height + _gap),
            half,
            height,
          ),
      ];
    }
    final total = _weights.reduce((a, b) => a + b);
    final free = width - _gap * (_weights.length - 1);
    double leftOf(int i) =>
        _weights.take(i).fold(0.0, (x, w) => x + w / total * free + _gap);
    return [
      for (final (i, weight) in _weights.indexed)
        Rect.fromLTWH(leftOf(i), 0, weight / total * free, height),
    ];
  }
}

class _TileBack extends StatelessWidget {
  const _TileBack();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      foregroundPainter: NotGoingLook.edge(
        colors,
        radius: NotGoingLook.tileRadius,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(NotGoingLook.tileRadius),
          gradient: NotGoingLook.down(NotGoingLook.tile(colors)),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NotGoingLook.tileRadius),
        gradient: NotGoingLook.down(NotGoingPaper.of(colors).fill),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: colors.isDark ? 0.8 : 0.4),
            offset: const Offset(0, 8),
            blurRadius: 18,
            spreadRadius: -8,
          ),
        ],
      ),
    );
  }
}

class _TileFace extends StatelessWidget {
  const _TileFace({
    required this.glyph,
    required this.label,
    required this.isSelected,
  });

  final NotGoingGlyph glyph;
  final String label;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final color = isSelected
        ? NotGoingPaper.of(colors).ink
        : colors.isDark
        ? const Color(0xFFE4E4EA)
        : colors.onSurface;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: color),
      duration: NotGoingLook.motion(context, NotGoingLook.swap),
      curve: ClassTicketLook.curve,
      builder: (_, value, _) => _content(value ?? color),
    );
  }

  Widget _content(Color color) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        NotGoingIcon(glyph, size: 20, color: color, stroke: 2),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: ClassTicketText.sora(
              12.5,
              weight: FontWeight.w600,
              color: color,
              spacing: -0.3,
              line: 18,
            ),
          ),
        ),
      ],
    ),
  );
}
