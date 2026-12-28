import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import 'agenda_pass_palette.dart';

/// A linha do dia: trilho com os compromissos daquele dia e a bolinha do
/// agora; no torneio, um trecho por dia do evento.
class AgendaPassDayLineView extends StatelessWidget {
  const AgendaPassDayLineView({
    super.key,
    required this.line,
    required this.palette,
  });

  static const _dot = 14.0;
  static const _blockHeight = 12.0;
  static const _blockTop = 1.0;
  static const _trackHeight = 6.0;
  static const _trackTop = 4.0;
  static const _labelTop = 18.0;
  static const _daySpanGap = 6.0;
  static const _minBlockWidth = 6.0;

  final AgendaPassDayLine line;
  final AgendaPassPalette palette;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final now = line.nowFraction;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (!line.isDaySpan) _bar(0, width, palette.track),
              if (!line.isDaySpan && now != null)
                _bar(0, width * now, palette.progress),
              for (final block in line.blocks) _block(block, width),
              if (line.isDaySpan && now != null)
                _bar(0, width * now, palette.accent),
              if (now != null) _nowDot(width * now),
              for (final label in _labels(width, scaler))
                Positioned(
                  left: label.left,
                  top: _labelTop,
                  child: Text(label.text, maxLines: 1, style: label.style),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _bar(double left, double width, Color color) => Positioned(
    left: left,
    top: _trackTop,
    width: width,
    height: _trackHeight,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(_trackHeight / 2),
      ),
    ),
  );

  Widget _block(AgendaPassDayBlock block, double width) {
    final gap = line.isDaySpan ? _daySpanGap / 2 : 0.0;
    final left = width * block.start + (block.start > 0 ? gap : 0);
    final right = width * block.end - (block.end < 1 ? gap : 0);
    final size = (right - left).clamp(_minBlockWidth, width);
    return Positioned(
      left: left.clamp(0.0, width - size),
      top: _blockTop,
      width: size,
      height: _blockHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _blockColor(block),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  Color _blockColor(AgendaPassDayBlock block) {
    if (!line.isDaySpan) {
      return block.isThis ? palette.accent : palette.otherBlock;
    }
    // Rolando, os dias viram trilho e o avanço corre por cima deles.
    return line.nowFraction == null ? palette.accent : palette.track;
  }

  Widget _nowDot(double x) => Positioned(
    left: x - _dot / 2,
    top: 0,
    width: _dot,
    height: _dot,
    child: DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, color: palette.ink),
    ),
  );

  /// Rótulos embaixo da linha. Quando dois se encostam, fica o deste
  /// compromisso; "agora" é o primeiro a sair.
  List<_LineLabel> _labels(double width, TextScaler scaler) {
    final placed = <_LineLabel>[];
    void place(String text, double center, {required bool strong}) {
      final style = AppTypography.mono(
        fontSize: 11,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
        color: strong ? palette.accent : palette.secondary,
        height: 14 / 11,
      );
      final textWidth = _measure(text, style, scaler);
      if (textWidth > width) return;
      final left = (center - textWidth / 2).clamp(0.0, width - textWidth);
      final label = _LineLabel(text, left, left + textWidth, style);
      if (placed.any(label.touches)) return;
      placed.add(label);
    }

    final ordered = [
      ...line.blocks.where((b) => b.isThis),
      ...line.blocks.where((b) => !b.isThis),
    ];
    for (final block in ordered) {
      final strong =
          block.isThis || (line.isDaySpan && line.nowFraction == null);
      place(block.label, width * (block.start + block.end) / 2, strong: strong);
    }
    final now = line.nowFraction;
    if (now != null && !line.isDaySpan) {
      place('agora', width * now, strong: false);
    }
    return placed;
  }

  double _measure(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

class _LineLabel {
  const _LineLabel(this.text, this.left, this.right, this.style);

  static const _minGap = 5.0;

  final String text;
  final double left;
  final double right;
  final TextStyle style;

  bool touches(_LineLabel other) =>
      left < other.right + _minGap && other.left < right + _minGap;
}
