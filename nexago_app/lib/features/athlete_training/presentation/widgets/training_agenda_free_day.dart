import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/athlete_training.dart';
import 'training_agenda_atoms.dart';
import 'training_origin_widgets.dart';

/// Dia sem treino: título, uma frase e a rede desenhada; embaixo, "Agendar
/// particular" ou "Mostrar todas as origens".
class TrainingAgendaFreeDay extends StatelessWidget {
  const TrainingAgendaFreeDay({
    super.key,
    required this.title,
    required this.text,
    this.onBook,
    this.onShowAll,
  });

  final String title;
  final String text;
  final VoidCallback? onBook;
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: ProfessorLinksStyle.display(
                        26,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      text,
                      style: AppTypography.ui(
                        fontSize: 14.5,
                        height: 1.38,
                        color: agendaMute(colors),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              CustomPaint(
                size: const Size(138, 88),
                painter: _NetPainter(
                  line: colors.onSurface,
                  mesh: colors.onSurfaceMuted,
                  ball: colors.brand,
                ),
              ),
            ],
          ),
          if (onBook != null) ...[
            const SizedBox(height: 14),
            AgendaPillButton(
              key: const Key('training-agenda-book'),
              label: 'Agendar particular',
              background: trainingOriginColor(TrainingOrigin.private),
              foreground: ProfessorLinksStyle.onBrand,
              onTap: onBook,
            ),
          ],
          if (onShowAll != null) ...[
            const SizedBox(height: 14),
            AgendaPillButton(
              key: const Key('training-agenda-show-all'),
              label: 'Mostrar todas as origens',
              background: colors.onSurface.withValues(alpha: 0.12),
              foreground: colors.onSurface,
              onTap: onShowAll,
            ),
          ],
        ],
      ),
    );
  }
}

/// Rede armada na areia e a bola ao lado, só no traço.
class _NetPainter extends CustomPainter {
  const _NetPainter({
    required this.line,
    required this.mesh,
    required this.ball,
  });

  final Color line;
  final Color mesh;
  final Color ball;

  @override
  void paint(Canvas canvas, Size size) {
    Paint pen(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path rope(double y) => Path()
      ..moveTo(14, y)
      ..relativeCubicTo(27, 5, 55, 5, 82, 0);

    canvas.drawPath(rope(26), pen(mesh, 1.5));
    for (final (x, y) in const [
      (28.0, 15.5),
      (42.0, 17.0),
      (55.0, 17.2),
      (68.0, 17.0),
      (82.0, 15.5),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 25), pen(mesh, 1.5));
    }
    canvas
      ..drawPath(rope(13), pen(line, 2))
      ..drawPath(rope(39), pen(line, 2))
      ..drawLine(const Offset(14, 80), const Offset(14, 8), pen(line, 2.5))
      ..drawLine(const Offset(96, 80), const Offset(96, 8), pen(line, 2.5))
      ..drawPath(
        Path()
          ..moveTo(2, 80)
          ..relativeCubicTo(20, -4, 38, 3, 62, 1)
          ..relativeCubicTo(24, -2, 44, -4, 72, -1),
        pen(line, 2.25),
      )
      ..drawCircle(const Offset(117, 67), 11.5, pen(ball, 2.25))
      ..drawPath(
        Path()
          ..moveTo(117, 67)
          ..relativeCubicTo(0, -5, 2.5, -8.5, 7, -10)
          ..moveTo(117, 67)
          ..relativeCubicTo(4, 2.5, 8, 2.5, 11.5, 0)
          ..moveTo(117, 67)
          ..relativeCubicTo(-4, 2.5, -5.5, 6.5, -4.5, 10.5),
        pen(ball, 1.75),
      );
  }

  @override
  bool shouldRepaint(_NetPainter old) =>
      old.line != line || old.mesh != mesh || old.ball != ball;
}
