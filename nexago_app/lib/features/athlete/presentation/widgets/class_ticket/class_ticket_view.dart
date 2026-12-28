import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/agenda/class_story.dart';
import '../../../domain/agenda/class_ticket_models.dart';
import 'class_ticket_back_face.dart';
import 'class_ticket_flip.dart';
import 'class_ticket_front.dart';
import 'class_ticket_look.dart';
import 'class_ticket_metrics.dart';
import 'class_ticket_stub.dart';

/// O bilhete inteiro: frente e verso, a virada e a sombra que o solta do
/// fundo. Pede a altura da frente; a que sobrar vira foto.
class ClassTicketView extends StatelessWidget {
  const ClassTicketView({
    super.key,
    required this.ticket,
    required this.metrics,
    required this.actions,
    required this.stats,
    required this.onOpenPlan,
  });

  final ClassTicket ticket;
  final ClassTicketMetrics metrics;
  final ClassTicketStubActions actions;
  final ClassStoryStats? stats;
  final VoidCallback? onOpenPlan;

  @override
  Widget build(BuildContext context) {
    final palette = ClassTicketLook.palette(context.themeColors, ticket.tone);
    final back = ticket.back;
    return ClassTicketPulse(
      trigger: ticket.entry.myRsvp,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          const Positioned(
            left: 18,
            right: 18,
            top: 24,
            bottom: 10,
            child: _Shadow(),
          ),
          ClassTicketFlip(
            front: (flip) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClassTicketFront(
                    ticket: ticket,
                    palette: palette,
                    metrics: metrics,
                    onFlip: flip,
                  ),
                ),
                ClassTicketStubFace(
                  ticket: ticket,
                  palette: palette,
                  minHeight: metrics.stubHeight,
                  actions: actions,
                  stats: stats,
                ),
              ],
            ),
            back: back == null
                ? null
                : (flip) => ClassTicketBackFace(
                    ticket: ticket,
                    back: back,
                    stubHeight: metrics.stubHeight,
                    onFlip: flip,
                    onOpen: onOpenPlan,
                  ),
          ),
        ],
      ),
    );
  }
}

class _Shadow extends StatelessWidget {
  const _Shadow();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(ClassTicketLook.radius),
      boxShadow: [
        BoxShadow(
          color: AppColors.black.withValues(
            alpha: context.themeColors.isDark ? 0.75 : 0.22,
          ),
          offset: const Offset(0, 22),
          blurRadius: 44,
        ),
      ],
    ),
  );
}

/// O clarão na cor do momento, atrás do bilhete.
class ClassTicketHalo extends StatelessWidget {
  const ClassTicketHalo({super.key, required this.tone});

  final ClassTicketTone tone;

  static const double _overflow = 60;
  static const double _top = -40;
  static const double _height = 460;

  @override
  Widget build(BuildContext context) {
    final palette = ClassTicketLook.palette(context.themeColors, tone);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -_overflow,
          right: -_overflow,
          top: _top,
          height: _height,
          child: AnimatedContainer(
            duration: ClassTicketLook.motion(context, ClassTicketLook.swap),
            decoration: BoxDecoration(
              gradient: RadialGradient(
                transform: const _Ellipse(),
                colors: [
                  palette.band.withValues(alpha: palette.halo),
                  palette.band.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Estica o clarão até a borda da caixa nos dois eixos.
class _Ellipse extends GradientTransform {
  const _Ellipse();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final side = bounds.shortestSide;
    final center = bounds.center;
    return Matrix4.translationValues(center.dx, center.dy, 0)
      ..scaleByDouble(bounds.width / side, bounds.height / side, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
  }

  @override
  bool operator ==(Object other) => other is _Ellipse;

  @override
  int get hashCode => (_Ellipse).hashCode;
}
