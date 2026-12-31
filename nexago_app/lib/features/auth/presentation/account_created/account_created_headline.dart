import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'account_created_entrance.dart';
import 'account_created_look.dart';
import 'account_created_metrics.dart';
import 'account_created_photo.dart';

/// Selo, título e a frase de apoio, sobre a foto.
class AccountCreatedHeadline extends StatelessWidget {
  const AccountCreatedHeadline({
    super.key,
    required this.metrics,
    required this.entrance,
  });

  final AccountCreatedMetrics metrics;
  final AccountCreatedEntrance entrance;

  /// Folga para o "C" e o "!" não serem cortados pelo recorte da linha.
  static const double _bleed = 8;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: entrance.clock,
        builder: (context, _) => Stack(
          children: [
            Positioned.fromRect(
              rect: Rect.fromCircle(
                center: metrics.sealCenter,
                radius: AccountCreatedMetrics.sealSize / 2,
              ),
              child: CustomPaint(painter: _SealPainter(entrance)),
            ),
            Positioned(
              left: metrics.margins.left + 4 - _bleed,
              top: metrics.titleTop,
              child: Semantics(
                header: true,
                label: AccountCreatedCopy.title,
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, line)
                        in AccountCreatedCopy.titleLines.indexed)
                      _line(i, line),
                  ],
                ),
              ),
            ),
            Positioned(
              left: metrics.margins.left + 4,
              top: metrics.subtitleTop,
              width: metrics.subtitleWidth,
              child: Opacity(
                opacity: entrance.subtitle,
                alwaysIncludeSemantics: true,
                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - entrance.subtitle)),
                  child: Text(
                    AccountCreatedCopy.subtitle,
                    textScaler: metrics.subtitleScaler,
                    style: AccountCreatedLook.subtitle,
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _line(int index, String text) {
    final shown = entrance.titleLine(index);
    return ClipRect(
      clipper: const _LineClipper(_bleed),
      child: FractionalTranslation(
        translation: Offset(0, 1.2 * (1 - shown)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _bleed),
          child: Text(
            text,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: AccountCreatedLook.title(metrics.titleSize),
          ),
        ),
      ),
    );
  }
}

/// Recorta a linha do título com sobra embaixo, por causa das descendentes.
class _LineClipper extends CustomClipper<Rect> {
  const _LineClipper(this.bleed);

  final double bleed;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -bleed, size.width, size.height + bleed);

  @override
  bool shouldReclip(_LineClipper oldClipper) => oldClipper.bleed != bleed;
}

class _SealPainter extends CustomPainter {
  _SealPainter(this.entrance) : super(repaint: entrance.clock);

  final AccountCreatedEntrance entrance;

  static const double _radius = 18;

  @override
  void paint(Canvas canvas, Size size) {
    final pop = entrance.sealDisc;
    if (pop <= 0) return;
    final fade = pop.clamp(0.0, 1.0);
    final center = size.center(Offset.zero);
    final scale = 0.5 + 0.5 * pop;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(scale)
      ..drawCircle(
        Offset.zero,
        _radius,
        Paint()..color = Color.fromRGBO(6, 26, 17, 0.82 * fade),
      );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.win.withValues(alpha: fade);
    if (entrance.sealRing > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: _radius),
        -math.pi / 2,
        2 * math.pi * entrance.sealRing,
        false,
        line..strokeWidth = 2.5,
      );
    }
    if (entrance.sealCheck > 0) {
      final check = Path()
        ..moveTo(-7.5, 0.5)
        ..lineTo(-2.2, 5.8)
        ..lineTo(8, -5);
      canvas.drawPath(
        _start(check, entrance.sealCheck),
        line..strokeWidth = 3.2,
      );
    }
    canvas.restore();
  }

  static Path _start(Path path, double share) {
    if (share >= 1) return path;
    final ui.PathMetric metric = path.computeMetrics().first;
    return metric.extractPath(0, metric.length * share);
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.entrance.clock != entrance.clock;
}

/// A luz que sai do sol e acende o selo. Só existe durante a entrada.
class AccountCreatedSpark extends StatelessWidget {
  const AccountCreatedSpark({
    super.key,
    required this.metrics,
    required this.entrance,
  });

  final AccountCreatedMetrics metrics;
  final AccountCreatedEntrance entrance;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _SparkPainter(
          entrance,
          AccountCreatedPhotoFrame(metrics).sun,
          metrics.sealCenter,
        ),
      );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.entrance, this.from, this.to)
      : super(repaint: entrance.clock);

  final AccountCreatedEntrance entrance;
  final Offset from;
  final Offset to;

  static const double _radius = 11;

  @override
  void paint(Canvas canvas, Size size) {
    final t = entrance.flight;
    if (t <= 0 || t >= 1) return;
    final way = to - from;
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(
        from.dx + way.dx * 0.07,
        from.dy + way.dy * 0.43,
        from.dx + way.dx * 0.52,
        from.dy + way.dy * 0.77,
        to.dx,
        to.dy,
      );
    final metric = path.computeMetrics().first;
    final at = metric.getTangentForOffset(metric.length * t)?.position;
    if (at == null) return;
    final fade = t < 0.15
        ? t / 0.15
        : t > 0.85
            ? (1 - t) / 0.15
            : 1.0;
    final radius = _radius * (1.7 - t);
    canvas
      ..drawCircle(
        at,
        radius * 1.9,
        Paint()
          ..color = const Color(0xFFFF7A33).withValues(alpha: 0.65 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15),
      )
      ..drawCircle(
        at,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFF6EC).withValues(alpha: fade),
              const Color(0xFFFFC79C).withValues(alpha: fade),
              const Color(0xFFFF7A33).withValues(alpha: 0.8 * fade),
            ],
            stops: const [0, 0.34, 0.72],
          ).createShader(Rect.fromCircle(center: at, radius: radius)),
      );
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.from != from || old.to != to;
}
