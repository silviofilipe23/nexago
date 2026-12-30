import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import 'evolution_look.dart';

/// A pilha virada para baixo: sem avaliação, com erro ou carregando.
class EvolutionFaceDown extends StatelessWidget {
  const EvolutionFaceDown.empty({super.key})
    : title = 'Nenhuma avaliação ainda.',
      detail =
          'Quando seu professor avaliar seus fundamentos no mês, a evolução '
          'aparece aqui.',
      onRetry = null;

  const EvolutionFaceDown.failed({super.key, required this.onRetry})
    : title = 'Não foi possível carregar suas avaliações.',
      detail = null;

  const EvolutionFaceDown.loading({super.key})
    : title = null,
      detail = null,
      onRetry = null;

  final String? title;
  final String? detail;
  final VoidCallback? onRetry;

  static const double _height = 300;
  static const double _drop = 12;
  static const double _step = 5;
  static const List<Color> _behind = [
    Color(0xFF151518),
    Color(0xFF1B1B1F),
    Color(0xFF222226),
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: _drop * _behind.length),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (i, color) in _behind.indexed)
          _sheet(_behind.length - i, color),
        Container(
          constraints: const BoxConstraints(minHeight: _height),
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.all(
              Radius.circular(EvolutionLook.radius),
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF2B2B31), Color(0xFF17171A)],
            ),
          ),
          child: CustomPaint(painter: const _BackPainter(), child: _content()),
        ),
      ],
    ),
  );

  Widget _sheet(int depth, Color color) => Positioned(
    left: depth * _step,
    right: depth * _step,
    top: depth * _drop,
    bottom: -depth * _drop,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(EvolutionLook.radius),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.12)),
      ),
    ),
  );

  Widget _content() {
    final title = this.title;
    final detail = this.detail;
    final onRetry = this.onRetry;
    if (title == null) {
      return Semantics(
        label: 'Carregando avaliações',
        child: const SizedBox(
          height: _height,
          child: Center(
            child: CircularProgressIndicator(color: AppColors.brand),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: onRetry != null,
            child: Text(
              title,
              style: ClassTicketText.sora(
                onRetry == null ? 30 : 28,
                weight: FontWeight.w800,
                color: AppColors.onSurface,
                spacing: -1.3,
                line: 32,
              ),
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 268),
              child: Text(
                detail,
                style: ClassTicketText.sora(
                  14,
                  weight: FontWeight.w500,
                  color: const Color(0xFFD0D0D6),
                  line: 20,
                ),
              ),
            ),
          ],
          if (onRetry != null) ...[const SizedBox(height: 92), _retry(onRetry)],
        ],
      ),
    );
  }

  Widget _retry(VoidCallback onRetry) => SumulaPressable(
    inkKey: const Key('evolution-retry'),
    label: 'Tentar de novo',
    onTap: onRetry,
    child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.brand,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Tentar de novo',
        style: ClassTicketText.sora(
          16,
          weight: FontWeight.w800,
          color: EvolutionLook.ink,
          spacing: -0.3,
          line: 22,
        ),
      ),
    ),
  );
}

/// O avesso da carta: o disco, a moldura tracejada e os arcos.
class _BackPainter extends CustomPainter {
  const _BackPainter();

  static const double _frame = 9;
  static const double _dash = 6;
  static const List<(double, double)> _arcs = [
    (36, 0.9),
    (64, 0.6),
    (92, 0.36),
    (120, 0.2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width - 66, 38),
      110,
      Paint()..color = AppColors.brand.withValues(alpha: 0.16),
    );
    final frame = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(_frame),
      const Radius.circular(17),
    );
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas
      ..save()
      ..clipRRect(frame);
    for (final (radius, alpha) in _arcs) {
      canvas.drawCircle(
        size.bottomRight(const Offset(-18, -18)),
        radius,
        arc..color = AppColors.brand.withValues(alpha: alpha),
      );
    }
    canvas.restore();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = AppColors.white.withValues(alpha: 0.34);
    for (final PathMetric metric
        in (Path()..addRRect(frame)).computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _dash * 2) {
        canvas.drawPath(metric.extractPath(at, at + _dash), line);
      }
    }
  }

  @override
  bool shouldRepaint(_BackPainter old) => false;
}
