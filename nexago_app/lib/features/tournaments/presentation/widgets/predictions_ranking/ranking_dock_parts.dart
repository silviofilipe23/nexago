import 'package:flutter/material.dart';

import '../tournament_poster/poster_atoms.dart';
import 'ranking_palette.dart';
import 'ranking_row_parts.dart';

/// A ação do polegar: a única peça laranja da seção.
class RankingDockAction extends StatelessWidget {
  const RankingDockAction({
    super.key,
    required this.label,
    required this.busy,
    required this.onTap,
  });

  static const double height = 56;
  static const double _padding = 20;
  static const double _spinnerSize = 22;
  static const double _spinnerStroke = 2.5;
  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(height / 2),
  );

  final String label;

  /// Em curso: o rótulo dá lugar ao indicador e o toque para.
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onTap = busy ? null : this.onTap;
    return Semantics(
      container: true,
      button: true,
      enabled: !busy,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: PosterPressable(
        onTap: onTap,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: RankingPalette.action,
            borderRadius: _radius,
          ),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _padding),
              child: Center(child: busy ? _spinner() : _label()),
            ),
          ),
        ),
      ),
    );
  }

  Widget _spinner() => const SizedBox.square(
    dimension: _spinnerSize,
    child: CircularProgressIndicator(
      strokeWidth: _spinnerStroke,
      color: RankingPalette.onAction,
    ),
  );

  Widget _label() => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      label,
      maxLines: 1,
      style: rankingRowText(
        size: 16,
        line: 20,
        weight: FontWeight.w700,
        color: RankingPalette.onAction,
      ),
    ),
  );
}

/// Apaga a lista atrás da doca: transparente no alto, opaco depois de [ramp]
/// pontos. Nunca recebe toque.
class RankingDockVeil extends StatelessWidget {
  const RankingDockVeil({super.key, required this.ramp});

  final double ramp;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: ramp,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  RankingPalette.sheet.withValues(alpha: 0),
                  RankingPalette.sheet,
                ],
              ),
            ),
          ),
        ),
        const Expanded(child: ColoredBox(color: RankingPalette.sheet)),
      ],
    ),
  );
}
