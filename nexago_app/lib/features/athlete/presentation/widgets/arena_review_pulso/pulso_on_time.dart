import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/arena_review_form_logic.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_look.dart';

/// "A quadra foi liberada no horário?" com Sim/Atrasou; tocar de novo desmarca.
class PulsoOnTime extends StatelessWidget {
  const PulsoOnTime({
    super.key,
    required this.value,
    required this.stacked,
    required this.onChanged,
  });

  final bool? value;

  /// Pergunta em cima da resposta, quando não cabem lado a lado.
  final bool stacked;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final question = ExcludeSemantics(
      child: Text(
        arenaReviewOnTimeQuestion,
        style: SumulaType.sora(
          13.5,
          line: 18,
          weight: FontWeight.w600,
          spacing: -0.13,
          color: PulsoLook.text,
        ),
      ),
    );
    final answer = Semantics(
      container: true,
      explicitChildNodes: true,
      label: arenaReviewOnTimeQuestion,
      child: _Segments(value: value, onChanged: onChanged),
    );
    return Padding(
      padding: const EdgeInsets.only(
        left: 20,
        right: ArenaPulsoMetrics.margin,
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [question, const SizedBox(height: 8), answer],
            )
          : Row(
              children: [
                Expanded(child: question),
                const SizedBox(width: 12),
                SizedBox(width: _Segments.width, child: answer),
              ],
            ),
    );
  }
}

class _Segments extends StatelessWidget {
  const _Segments({required this.value, required this.onChanged});

  final bool? value;
  final ValueChanged<bool?> onChanged;

  static const double width = 184;
  static const double _height = 48;
  static const double _pad = 4;

  void _tap(bool answer) {
    HapticFeedback.selectionClick();
    onChanged(value == answer ? null : answer);
  }

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: _height),
        decoration: BoxDecoration(
          color: PulsoLook.white(0.09),
          borderRadius: AppRadii.pillAll,
          border: Border.all(color: PulsoLook.white(0.11)),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: _thumb(context)),
            Row(
              children: [
                _segment('Sim', true, const ValueKey('arena-review-on-time-yes')),
                _segment(
                  'Atrasou',
                  false,
                  const ValueKey('arena-review-on-time-late'),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _thumb(BuildContext context) => Padding(
        padding: const EdgeInsets.all(_pad),
        child: AnimatedAlign(
          alignment:
              value == false ? Alignment.centerRight : Alignment.centerLeft,
          duration: PulsoMotion.of(context, PulsoMotion.lens),
          curve: PulsoMotion.ease,
          child: AnimatedOpacity(
            opacity: value == null ? 0 : 1,
            duration: PulsoMotion.of(context, PulsoMotion.light),
            child: const FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: PulsoLook.text,
                  borderRadius: AppRadii.pillAll,
                ),
              ),
            ),
          ),
        ),
      );

  Widget _segment(String label, bool answer, Key key) {
    final selected = value == answer;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          key: key,
          onTap: () => _tap(answer),
          borderRadius: AppRadii.pillAll,
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minHeight: _height - 2),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              style: SumulaType.sora(
                14,
                line: 20,
                weight: FontWeight.w600,
                color: selected ? PulsoLook.onBrand : PulsoLook.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
