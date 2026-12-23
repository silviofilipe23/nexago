import 'package:flutter/material.dart';

import '../../../domain/podium/tournament_podium_view.dart';
import 'podium_beam.dart';
import 'podium_motion.dart';
import 'podium_palette.dart';
import 'podium_pending_stage.dart';
import 'podium_stage_metrics.dart';
import 'podium_step_column.dart';

/// O palco: os degraus do pódio, ou o bloco da final por jogar.
///
/// Desenha a altura que o pai der, sempre a partir da base. As alturas já
/// contam o topo da tela (voltar + título, [topBarReserve]), que flutua por
/// cima; a área segura do aparelho não entra: o pai soma o
/// `padding.top` e o facho de luz ocupa a sobra.
class PodiumStage extends StatelessWidget {
  const PodiumStage({
    super.key,
    required this.category,
    required this.selectedPlace,
    required this.collapse,
    required this.onSelectPlace,
    this.onOpenFinalist,
  });

  /// Altura com o palco inteiro.
  static double expandedHeightOf(PodiumCategoryView category) =>
      PodiumStageMetrics.expandedHeightOf(category);

  /// Altura da faixa que fica presa no topo.
  static const double collapsedHeight = PodiumStageMetrics.collapsed;

  /// Espaço livre no alto para o topo da tela, em qualquer encolhimento.
  static const double topBarReserve = PodiumStageMetrics.topBarReserve;

  final PodiumCategoryView category;

  /// 1..3; 4 = faixa do atleta de fora (nenhum degrau aceso).
  final int selectedPlace;

  /// 0 = palco inteiro, 1 = faixa baixa.
  final double collapse;

  /// Chamado também no degrau já aceso; quem monta decide o que fazer.
  final ValueChanged<int> onSelectPlace;

  /// Final por jogar: toque numa finalista com perfil no app.
  final ValueChanged<PodiumFinalistView>? onOpenFinalist;

  @override
  Widget build(BuildContext context) {
    final t = collapse.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth,
          constraints.hasBoundedHeight
              ? constraints.maxHeight
              : PodiumStageMetrics.mix(
                  expandedHeightOf(category),
                  collapsedHeight,
                  t,
                ),
        );
        return ClipRect(
          clipper: const _StageClipper(),
          child: ColoredBox(
            color: PodiumPalette.of(context).ground,
            child: SizedBox.fromSize(
              size: size,
              child: category.steps.isEmpty
                  ? PodiumPendingStage(
                      category: category,
                      size: size,
                      collapse: t,
                      onOpenFinalist: onOpenFinalist,
                    )
                  : _PodiumSteps(
                      category: category,
                      selectedPlace: selectedPlace,
                      size: size,
                      collapse: t,
                      onSelectPlace: onSelectPlace,
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Corta em cima e embaixo (os degraus sobem de baixo). Dos lados não: numa
/// coluna mais estreita que a tela (tablet) o facho terminaria num risco.
class _StageClipper extends CustomClipper<Rect> {
  const _StageClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, 0, size.width * 2, size.height);

  @override
  bool shouldReclip(_StageClipper oldClipper) => false;
}

class _PodiumSteps extends StatelessWidget {
  const _PodiumSteps({
    required this.category,
    required this.selectedPlace,
    required this.size,
    required this.collapse,
    required this.onSelectPlace,
  });

  /// O campeão sobe por último.
  static const _delays = [
    Duration(milliseconds: 140),
    Duration(milliseconds: 70),
    Duration.zero,
  ];
  static const _riseDuration = Duration(milliseconds: 440);
  static const _riseCurve = Cubic(0.2, 0.9, 0.25, 1);

  /// Ordem de pintura: o bloco mais alto fica na frente dos vizinhos.
  static const _paintOrder = [2, 3, 1];

  final PodiumCategoryView category;
  final int selectedPlace;
  final Size size;
  final double collapse;
  final ValueChanged<int> onSelectPlace;

  @override
  Widget build(BuildContext context) {
    final lit = category.stepAt(selectedPlace);
    return Stack(
      children: [
        Positioned.fill(
          child: _StepBeam(
            category: category,
            step: lit,
            size: size,
            collapse: collapse,
          ),
        ),
        for (final place in _paintOrder)
          if (category.stepAt(place) case final step?) _column(context, step),
      ],
    );
  }

  Widget _column(BuildContext context, PodiumStepView step) {
    final palette = PodiumPalette.of(context);
    final slot = PodiumStepSlot.of(step.place, category);
    final widthScale = size.width / PodiumStageMetrics.referenceWidth;
    final width = slot.width * widthScale;

    return Positioned(
      left: slot.left * widthScale,
      width: width,
      bottom: 0,
      child: PodiumEntrance(
        key: ValueKey('${category.categoryId}/${step.place}'),
        delay: _delays[step.place - 1],
        duration: _riseDuration,
        curve: _riseCurve,
        builder: (value, child) => FractionalTranslation(
          translation: Offset(0, 1 - value),
          child: child,
        ),
        child: PodiumStepColumn(
          step: step,
          slot: slot,
          sizes: PodiumStepSizes.of(step, individual: category.isIndividual),
          width: width,
          unit: PodiumStageMetrics.contentUnit(size.width),
          stageHeight: PodiumStageMetrics.expandedHeightOf(category),
          collapse: collapse,
          selected: step.place == selectedPlace,
          notchColor: category.outsider == null
              ? palette.ground
              : palette.strip,
          onTap: () => onSelectPlace(step.place),
        ),
      ),
    );
  }
}

/// O facho desliza até o degrau aceso e some com o encolhimento.
class _StepBeam extends StatelessWidget {
  const _StepBeam({
    required this.category,
    required this.step,
    required this.size,
    required this.collapse,
  });

  static const double _width = 220;
  static const double _overlap = 6;
  static const _slide = Duration(milliseconds: 320);
  static const _curve = Cubic(0.2, 0.8, 0.2, 1);

  final PodiumCategoryView category;

  /// Nulo quando nenhum degrau está aceso: o facho apaga onde estava.
  final PodiumStepView? step;
  final Size size;
  final double collapse;

  @override
  Widget build(BuildContext context) {
    final step = this.step;
    final target = step ?? category.steps.first;
    final tone = PodiumPalette.of(context).step(target.place).beam;
    final sizes = PodiumStepSizes.of(target, individual: category.isIndividual);
    final widthScale = size.width / PodiumStageMetrics.referenceWidth;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _slide;

    return TweenAnimationBuilder<double>(
      tween: Tween(end: PodiumStepSlot.of(target.place, category).center),
      duration: duration,
      curve: _curve,
      builder: (_, center, __) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: step == null ? tone.withValues(alpha: 0) : tone),
        duration: duration,
        curve: _curve,
        builder: (_, color, __) => CustomPaint(
          painter: PodiumBeamPainter(
            center: center * widthScale,
            width: _width * widthScale,
            height: size.height - sizes.heightAt(collapse) + _overlap,
            color: (color ?? tone).withValues(
              alpha: (color ?? tone).a * (1 - collapse),
            ),
          ),
        ),
      ),
    );
  }
}
