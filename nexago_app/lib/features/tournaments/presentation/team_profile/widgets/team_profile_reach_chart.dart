import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import 'team_profile_palette.dart';

/// Gráfico "Até onde chegou": um ponto por torneio, mais alto quanto mais
/// longe a equipe foi.
class TeamProfileReachChart extends StatelessWidget {
  const TeamProfileReachChart({super.key, required this.points});

  static const double _height = 156;

  /// Faixa dos pontos: campeã em cima, a fase mais baixa embaixo.
  static const double _top = 28;
  static const double _bottom = 104;
  static const double _dot = 7;
  static const double _halo = 11;

  /// Do mais antigo ao mais recente.
  final List<TeamReachPoint> points;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    return Semantics(
      image: true,
      label:
          'Resultado por torneio, do mais antigo ao mais recente: '
          '${points.map((p) => '${p.monthLabel} ${p.stage.spokenLabel}').join(', ')}',
      excludeSemantics: true,
      child: SizedBox(
        height: _height,
        // Os rótulos têm lugar contado: não crescem com a fonte do sistema.
        child: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(
            builder: (_, constraints) {
              final step = constraints.maxWidth / points.length;
              final centers = [
                for (final (i, point) in points.indexed)
                  Offset(
                    step * (i + 0.5),
                    _bottom - point.height * (_bottom - _top),
                  ),
              ];
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _LinePainter(
                        centers: centers,
                        dots: [for (final p in points) palette.stage(p.stage)],
                        line: palette.line,
                        halo: palette.sheet,
                      ),
                    ),
                  ),
                  for (final (i, point) in points.indexed) ...[
                    _label(
                      center: centers[i].dx,
                      width: step,
                      top: centers[i].dy + (point.isDip ? 11 : -29),
                      text: point.label,
                      style: AppTypography.mono(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        height: 18 / 14,
                        color: palette.stage(point.stage),
                      ),
                    ),
                    _label(
                      center: centers[i].dx,
                      width: step,
                      top: 138,
                      text: point.monthLabel,
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 16 / 12,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static Widget _label({
    required double center,
    required double width,
    required double top,
    required String text,
    required TextStyle style,
  }) => Positioned(
    left: center - width / 2,
    top: top,
    width: width,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(text, maxLines: 1, style: style),
        ),
      ),
    ),
  );
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.centers,
    required this.dots,
    required this.line,
    required this.halo,
  });

  final List<Offset> centers;
  final List<Color> dots;
  final Color line;

  /// Cor da folha: abre um respiro entre a linha e o ponto.
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()..addPolygon(centers, false),
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    for (final (i, center) in centers.indexed) {
      canvas
        ..drawCircle(center, TeamProfileReachChart._halo, Paint()..color = halo)
        ..drawCircle(
          center,
          TeamProfileReachChart._dot,
          Paint()..color = dots[i],
        );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      !listEquals(old.centers, centers) ||
      !listEquals(old.dots, dots) ||
      old.line != line ||
      old.halo != halo;
}
