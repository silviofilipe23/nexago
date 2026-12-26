import 'package:flutter/material.dart';

/// Faixa horizontal em que cada cartão para alinhado à margem.
///
/// `Row` rolável em vez de lista: são poucos cartões, e assim todos existem
/// para o leitor de tela.
class PublicProfileSnapStrip extends StatelessWidget {
  const PublicProfileSnapStrip({
    super.key,
    required this.label,
    required this.itemExtent,
    required this.gap,
    required this.margin,
    required this.children,
  });

  /// Nome da faixa para o leitor de tela.
  final String label;
  final double itemExtent;
  final double gap;
  final double margin;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: label,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: _SnapPhysics(
            step: itemExtent + gap,
            parent: const BouncingScrollPhysics(),
          ),
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: Row(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) SizedBox(width: gap),
                SizedBox(width: itemExtent, child: child),
              ],
            ],
          ),
        ),
      );
}

class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({required this.step, super.parent});

  /// Quanto à frente, em segundos, a velocidade do dedo conta.
  static const double _reach = 0.2;

  final double step;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(step: step, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final landing = position.pixels + velocity * _reach;
    final target = ((landing / step).round() * step)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    final tolerance = toleranceFor(position);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
