import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import 'season_style.dart';

/// As vagas ocupadas em duas colunas, lidas de cima para baixo.
class SeasonFinalSeats extends StatelessWidget {
  const SeasonFinalSeats({super.key, required this.seats});

  final List<LeagueFinalSeat> seats;

  @override
  Widget build(BuildContext context) {
    final rows = (seats.length / 2).ceil();
    return Column(
      children: [
        for (var i = 0; i < rows; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: _Seat(seat: seats[i])),
              Expanded(
                child: i + rows < seats.length
                    ? _Seat(seat: seats[i + rows])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
      ],
    );
  }
}

class _Seat extends StatelessWidget {
  const _Seat({required this.seat});

  static const double _rankWidth = 20;

  final LeagueFinalSeat seat;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = seat.isViewer ? colors.win : colors.onSurface;
    final style = SeasonStyle.text(13, 20, weight: FontWeight.w600, color: ink);
    return Semantics(
      label: seat.semanticLabel,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: _rankWidth),
              child: Text(
                seat.rankLabel,
                style: style.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(seat.name, style: style)),
          ],
        ),
      ),
    );
  }
}

/// "Corte hoje: 640 pts" e o tracejado até a borda.
class SeasonCutLine extends StatelessWidget {
  const SeasonCutLine({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = context.themeColors.pending;
    return Row(
      children: [
        Text(
          label,
          style: SeasonStyle.text(
            12,
            16,
            weight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: CustomPaint(
            size: const Size.fromHeight(_DashPainter.stroke),
            painter: _DashPainter(color.withValues(alpha: 0.56)),
          ),
        ),
      ],
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  static const double stroke = 2;
  static const double _dash = 6;
  static const double _gap = 4;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = stroke;
    final y = size.height / 2;
    for (var x = 0.0; x + _dash <= size.width; x += _dash + _gap) {
      canvas.drawLine(Offset(x, y), Offset(x + _dash, y), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => oldDelegate.color != color;
}
