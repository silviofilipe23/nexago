import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'account_created_entrance.dart';
import 'account_created_icons.dart';
import 'account_created_look.dart';
import 'account_created_metrics.dart';

/// Os três passos: deitados numa fila com a folha recolhida, em pé e com a
/// explicação de cada um com ela aberta. [openness] leva de um ao outro.
class AccountCreatedSteps extends StatelessWidget {
  const AccountCreatedSteps({
    super.key,
    required this.metrics,
    required this.entrance,
    required this.openness,
    required this.detailOpacity,
  });

  final AccountCreatedMetrics metrics;
  final AccountCreatedEntrance entrance;
  final double openness;
  final double detailOpacity;

  static const _glyphs = {
    AccountCreatedStep.sport: AccountCreatedGlyph.ball,
    AccountCreatedStep.level: AccountCreatedGlyph.bars,
    AccountCreatedStep.profile: AccountCreatedGlyph.person,
  };

  @override
  Widget build(BuildContext context) => Stack(
        // O brilho do passo aceso passa da coluna.
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ThreadPainter(
                  collapsed: metrics.collapsedSteps,
                  expanded: metrics.expandedSteps,
                  labelRights: metrics.rowMode == StepsRowMode.inline
                      ? metrics.collapsedLabelRights
                      : null,
                  openness: openness,
                  opacity: entrance.thread,
                ),
              ),
            ),
          ),
          for (final step in AccountCreatedStep.values) ..._step(step),
        ],
      );

  List<Widget> _step(AccountCreatedStep step) {
    final from = metrics.collapsedSteps[step.index];
    final to = metrics.expandedSteps[step.index];
    final icon = Offset.lerp(from.icon, to.icon, openness)!;
    final label = Offset.lerp(from.label, to.label, openness)!;
    final size = lerpDouble(
      AccountCreatedMetrics.iconCollapsed,
      AccountCreatedMetrics.iconExpanded,
      openness,
    )!;
    final pop = entrance.step(step.index);
    final fade = pop.clamp(0.0, 1.0);
    final nameShown =
        metrics.rowMode == StepsRowMode.icons ? detailOpacity : 1.0;

    Widget popping(Widget child, double opacity) => Opacity(
          opacity: opacity,
          alwaysIncludeSemantics: true,
          child: Transform.scale(scale: 0.5 + 0.5 * pop, child: child),
        );

    return [
      Positioned(
        left: icon.dx,
        top: icon.dy,
        width: size,
        height: size,
        child: popping(
          _StepIcon(
            glyph: _glyphs[step]!,
            isNext: step == AccountCreatedStep.sport,
          ),
          fade,
        ),
      ),
      Positioned(
        left: label.dx,
        top: label.dy,
        child: Semantics(
          label: 'Passo ${step.index + 1}: ${step.label}. ${step.detail}',
          excludeSemantics: true,
          child: popping(
            Text(
              step.label,
              maxLines: 1,
              softWrap: false,
              style: AccountCreatedLook.stepName,
            ),
            fade * nameShown,
          ),
        ),
      ),
      Positioned(
        left: icon.dx +
            AccountCreatedMetrics.iconExpanded +
            AccountCreatedMetrics.gap,
        top: icon.dy + metrics.stepNameHeight + 1,
        width: metrics.detailWidth,
        child: ExcludeSemantics(
          child: Opacity(
            opacity: detailOpacity,
            child: Text(step.detail, style: AccountCreatedLook.caption),
          ),
        ),
      ),
    ];
  }
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({required this.glyph, required this.isNext});

  final AccountCreatedGlyph glyph;

  /// O passo que vem agora, aceso.
  final bool isNext;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isNext ? null : AccountCreatedLook.warm(0.11),
          gradient: isNext
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.brandHover, AppColors.brand],
                  stops: [0, 0.7],
                )
              : null,
          border: isNext
              ? null
              : Border.all(color: AccountCreatedLook.warm(0.30), width: 1.5),
          boxShadow: isNext
              ? [
                  BoxShadow(
                    color: AppColors.brand.withValues(alpha: 0.7),
                    blurRadius: 16,
                    spreadRadius: -2,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: AccountCreatedIcon(
            glyph,
            size: 20,
            color: isNext
                ? AccountCreatedLook.onBrand
                : AccountCreatedLook.onPhoto,
          ),
        ),
      );
}

/// O fio entre um passo e o outro: deitado na fila, em pé na lista.
class _ThreadPainter extends CustomPainter {
  const _ThreadPainter({
    required this.collapsed,
    required this.expanded,
    required this.labelRights,
    required this.openness,
    required this.opacity,
  });

  final List<StepSpot> collapsed;
  final List<StepSpot> expanded;

  /// Na fila com o nome ao lado, o fio sai depois do nome.
  final List<double>? labelRights;
  final double openness;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    const small = AccountCreatedMetrics.iconCollapsed;
    const large = AccountCreatedMetrics.iconExpanded;
    for (var i = 0; i < collapsed.length - 1; i++) {
      final a = collapsed[i].icon, b = collapsed[i + 1].icon;
      final start = labelRights?[i] ?? a.dx + small;
      final free = b.dx - start;
      final inset = free >= 34 ? 9.0 : 6.0;
      final lying = (
        Offset(start + inset, a.dy + small / 2),
        Offset(b.dx - inset, b.dy + small / 2),
      );
      final standing = (
        expanded[i].icon + const Offset(large / 2, large + 6),
        expanded[i + 1].icon + const Offset(large / 2, -6),
      );
      final color =
          i == 0 ? AppColors.brandHover : AccountCreatedLook.warm(0.34);
      canvas.drawLine(
        Offset.lerp(lying.$1, standing.$1, openness)!,
        Offset.lerp(lying.$2, standing.$2, openness)!,
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: color.a * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_ThreadPainter old) =>
      old.openness != openness ||
      old.opacity != opacity ||
      old.collapsed != collapsed;
}
