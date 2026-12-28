import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/class_directory.dart';
import '../../../domain/class_directory_logic.dart';
import 'palco_look.dart';

/// Anel de lugares da turma: um traço por lugar, os livres em verde no fim.
/// Sem vaga (também sem capacidade publicada) fica todo em âmbar.
class PalcoSeatRing extends StatelessWidget {
  const PalcoSeatRing({super.key, required this.item, this.size = full});

  final DirectoryClass item;
  final double size;

  /// Diâmetro no desenho.
  static const double full = 88;

  /// Do lado do anel até o texto do centro.
  static const double _inset = 0.13;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _SeatPainter(
          capacity: item.capacity,
          open: item.openSpots,
          takenColor:
              item.openSpots == 0 ? colors.pending : PalcoLook.seat(colors),
          openColor: colors.win,
        ),
        child: Padding(
          padding: EdgeInsets.all(size * _inset),
          // O centro não cresce para fora do anel.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: PalcoLook.maxFixedTextScale,
              child: _center(colors),
            ),
          ),
        ),
      ),
    );
  }

  Widget _center(AppThemeColors colors) {
    TextStyle label(double size, Color color) => SumulaType.sora(
          size,
          line: 14,
          weight: FontWeight.w700,
          spacing: -0.2,
          color: color,
        );
    if (item.openSpots == 0) {
      return Text(directorySpotsLabel(0), style: label(14, colors.pending));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${item.openSpots}',
          style: SumulaType.sora(
            28,
            line: 30,
            weight: FontWeight.w800,
            spacing: -1,
            color: colors.onSurface,
          ),
        ),
        Text(
          item.openSpots == 1 ? 'vaga' : 'vagas',
          style: label(12, colors.win),
        ),
      ],
    );
  }
}

/// O anel e "9 de 12" embaixo dele.
class PalcoSeats extends StatelessWidget {
  const PalcoSeats({super.key, required this.item, required this.size});

  final DirectoryClass item;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        child: Column(
          children: [
            PalcoSeatRing(item: item, size: size),
            if (item.capacity > 0) ...[
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${item.taken} de ${item.capacity}',
                  maxLines: 1,
                  style: SumulaType.sora(
                    11,
                    line: 16,
                    color: PalcoLook.quiet(context.themeColors),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

class _SeatPainter extends CustomPainter {
  const _SeatPainter({
    required this.capacity,
    required this.open,
    required this.takenColor,
    required this.openColor,
  });

  final int capacity;
  final int open;
  final Color takenColor;
  final Color openColor;

  static const double _radius = 39;
  static const double _thin = 5;
  static const double _thick = 8;

  /// Vão entre dois traços, em radianos (4 pontos no arco).
  static const double _gap = 4 / _radius;

  /// O primeiro traço começa logo depois do alto do anel.
  static const double _start = -88 * math.pi / 180;

  /// Acima disto os traços viram ruído: um arco para os ocupados e outro para
  /// os livres.
  static const int _maxStrokes = 16;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / PalcoSeatRing.full);
    if (capacity >= 1 && capacity <= _maxStrokes) {
      _strokes(canvas);
    } else if (open == 0) {
      canvas.drawCircle(Offset.zero, _radius, _paint(takenColor, _thin));
    } else {
      _arcs(canvas);
    }
    canvas.restore();
  }

  void _strokes(Canvas canvas) {
    final step = 2 * math.pi / capacity;
    for (var i = 0; i < capacity; i++) {
      _arc(
        canvas,
        _start + i * step,
        step - _gap,
        isOpen: i >= capacity - open,
      );
    }
  }

  void _arcs(Canvas canvas) {
    const turn = 2 * math.pi;
    final hasTaken = open < capacity;
    // Um lugar em cem, livre ou ocupado, ainda tem de aparecer.
    final openSweep = (turn * open / capacity - _gap)
        .clamp(_gap, turn - (hasTaken ? 3 : 1) * _gap);
    if (hasTaken) {
      _arc(canvas, _start, turn - openSweep - 2 * _gap, isOpen: false);
    }
    _arc(
      canvas,
      _start + turn - _gap - openSweep,
      openSweep,
      isOpen: true,
    );
  }

  void _arc(
    Canvas canvas,
    double start,
    double sweep, {
    required bool isOpen,
  }) =>
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: _radius),
        start,
        sweep,
        false,
        _paint(isOpen ? openColor : takenColor, isOpen ? _thick : _thin),
      );

  static Paint _paint(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  @override
  bool shouldRepaint(_SeatPainter old) =>
      old.capacity != capacity ||
      old.open != open ||
      old.takenColor != takenColor ||
      old.openColor != openColor;
}
