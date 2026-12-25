import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_palette.dart';

/// Os três números do alto da folha de uma pessoa, em colunas iguais.
class RankingPersonStats extends StatelessWidget {
  const RankingPersonStats({super.key, required this.stats});

  final List<PredictionPersonStat> stats;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 14),
    // Nota vazia ou de duas linhas não muda a altura de uma coluna só.
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          for (final stat in stats) Expanded(child: _Stat(stat: stat)),
        ],
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.stat});

  static const String _ordinal = 'º';
  static const double _suffixGap = 6;
  static const double _numberSize = 28;
  static const double _numberHeight = 34;

  final PredictionPersonStat stat;

  bool get _isOrdinal => stat.suffix == _ordinal;

  /// "6º lugar, subiu 1" ou "10 de 12 acertos, 2 em jogo".
  String get _semanticLabel {
    final gap = _isOrdinal || stat.suffix.isEmpty ? '' : ' ';
    final number = '${stat.value}$gap${stat.suffix} ${stat.label}';
    return stat.note.isEmpty ? number : '$number, ${stat.note}';
  }

  Color get _noteColor => switch (stat.tone) {
    PredictionStatTone.neutral => RankingPalette.softInk,
    PredictionStatTone.up => RankingPalette.up,
    PredictionStatTone.down => RankingPalette.down,
  };

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: _semanticLabel,
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Em aparelho estreito "10 de 12" encolhe em vez de quebrar; a altura
        // fixa segura o rótulo na mesma linha dos vizinhos.
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(_numberHeight),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: _number(),
          ),
        ),
        Text(stat.label, style: _line(FontWeight.w600, RankingPalette.ink)),
        if (stat.note.isNotEmpty)
          Text(stat.note, style: _line(FontWeight.w500, _noteColor)),
      ],
    ),
  );

  Widget _number() => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Text(
        stat.value,
        style: AppTypography.mono(
          fontSize: _numberSize,
          color: RankingPalette.ink,
          height: _numberHeight / _numberSize,
          letterSpacing: -1.6,
        ),
      ),
      if (stat.suffix.isNotEmpty) ...[
        if (!_isOrdinal) const SizedBox(width: _suffixGap),
        Text(
          stat.suffix,
          style: AppTypography.soraRegular(
            fontSize: 17,
            color: RankingPalette.ink,
            height: 1,
            letterSpacing: -0.4,
          ),
        ),
      ],
    ],
  );

  TextStyle _line(FontWeight weight, Color color) => AppTypography.soraRegular(
    fontSize: 13,
    fontWeight: weight,
    color: color,
    height: 18 / 13,
    letterSpacing: -0.2,
  );
}
