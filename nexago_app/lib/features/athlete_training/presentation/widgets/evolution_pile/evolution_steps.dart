import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/evolution_pile.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_glyph.dart';
import 'evolution_look.dart';
import 'evolution_metrics.dart';

/// A escada das notas no pé da carta: um degrau por mês, o escolhido cheio.
class EvolutionSteps extends StatelessWidget {
  const EvolutionSteps({
    super.key,
    required this.card,
    required this.layout,
    required this.material,
    required this.selected,
    required this.focusMonths,
    required this.ratio,
    this.onStep,
  });

  final EvolutionCard card;
  final EvolutionCardLayout layout;
  final EvolutionMaterial material;
  final int selected;

  /// Os meses em que o fundamento foi foco, por posição na série.
  final Set<int> focusMonths;
  final double ratio;

  /// Só com a carta aberta.
  final ValueChanged<int>? onStep;

  static const double _reach = 24;
  static const double _minTap = 64;
  static const double _flag = 14;

  @override
  Widget build(BuildContext context) {
    final count = card.points.length;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth / count;
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _StairsPainter(
                  heights: layout.steps,
                  selected: count > 1 ? selected : null,
                  material: material,
                ),
              ),
            ),
            for (var i = 0; i < count; i++)
              ..._month(i, width, isAlone: count == 1),
          ],
        );
      },
    );
  }

  List<Widget> _month(int i, double width, {required bool isAlone}) {
    final point = card.points[i];
    final isOn = i == selected;
    final top = layout.steps[i];
    final onStep = this.onStep;
    final wasFocus = focusMonths.contains(i);
    final onColumn = isOn && !isAlone ? EvolutionLook.ink : null;
    return [
      if (!isAlone)
        Positioned(
          left: width * i,
          width: width,
          bottom: top + 4,
          child: _label(
            evolutionScoreLabel(point.score),
            layout.valueSize,
            FontWeight.w800,
            isOn ? material.ink : material.soft,
          ),
        ),
      Positioned(
        left: width * i,
        width: width,
        bottom: 8,
        child: _label(
          evolutionMonthShort(point.period),
          12,
          FontWeight.w700,
          onColumn ?? (isOn ? material.ink : material.soft),
        ),
      ),
      if (onStep != null && wasFocus)
        Positioned(
          left: width * (i + 0.5) - _flag / 2,
          bottom: 16 + 16 * ratio,
          child: EvolutionFlag(
            size: _flag,
            fill: onColumn ?? material.line,
            stroke: onColumn ?? material.line,
          ),
        ),
      if (onStep != null && !isAlone)
        Positioned(
          left: width * i,
          width: width,
          bottom: 0,
          height: top + _reach < _minTap ? _minTap : top + _reach,
          child: SumulaPressable(
            inkKey: Key('evolution-step-${point.period}'),
            label: evolutionPointSpoken(card, i, wasFocus: wasFocus),
            selected: isOn,
            radius: 0,
            onTap: () => onStep(i),
            child: const SizedBox.expand(),
          ),
        ),
    ];
  }

  static Widget _label(
    String text,
    double px,
    FontWeight weight,
    Color color,
  ) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: ClassTicketText.sora(
          px,
          weight: weight,
          color: color,
          spacing: -0.3,
          line: px + 4,
        ),
      ),
    ),
  );
}

class _StairsPainter extends CustomPainter {
  const _StairsPainter({
    required this.heights,
    required this.selected,
    required this.material,
  });

  final List<double> heights;

  /// `null` com um mês só: não há o que escolher.
  final int? selected;
  final EvolutionMaterial material;

  static const double _line = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / heights.length;
    final line = Paint()..color = material.line;
    for (final (i, height) in heights.indexed) {
      final top = size.height - height;
      canvas
        ..drawRect(
          Rect.fromLTRB(width * i, top, width * (i + 1), size.height),
          Paint()..color = i == selected ? material.full : material.step,
        )
        ..drawRect(Rect.fromLTWH(width * i, top, width, _line), line);
      if (i == 0) continue;
      final before = size.height - heights[i - 1];
      canvas.drawRect(
        Rect.fromLTRB(
          width * i - _line / 2,
          top < before ? top : before,
          width * i + _line / 2,
          (top < before ? before : top) + _line,
        ),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_StairsPainter old) =>
      old.heights != heights ||
      old.selected != selected ||
      old.material != material;
}
