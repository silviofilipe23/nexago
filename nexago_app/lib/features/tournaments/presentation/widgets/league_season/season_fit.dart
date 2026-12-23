import 'package:flutter/material.dart';

/// Quanto a página pode se espalhar na altura que o cartão tem. O enfeite (o
/// número, a capa, os degraus) encolhe antes da informação.
enum SeasonFit {
  /// Telefone baixo, ou letra grande no aparelho comum.
  compact(padding: 16, blockGap: 12, coverFoot: 10, coverGap: 10),

  /// O telefone comum.
  normal(padding: 20, blockGap: 16, coverFoot: 14, coverGap: 14),

  /// Telefone alto e tablet.
  roomy(padding: 20, blockGap: 16, coverFoot: 16, coverGap: 16);

  const SeasonFit({
    required this.padding,
    required this.blockGap,
    required this.coverFoot,
    required this.coverGap,
  });

  /// Respiro do cartão em cima e embaixo.
  final double padding;

  /// Entre dois blocos do corpo.
  final double blockGap;

  /// No claro: do texto ao corte da capa e do corte ao bloco seguinte.
  final double coverFoot;
  final double coverGap;

  bool get isCompact => this == compact;
  bool get isRoomy => this == roomy;

  static const double _normalFrom = 578;
  static const double _roomyFrom = 650;
  static const double _bodyText = 16;

  /// O nível para um cartão de [height]. A altura é medida em relação à letra:
  /// com letra maior cabe menos no mesmo cartão.
  static SeasonFit of(double height, TextScaler scaler) {
    final relative = height * _bodyText / scaler.scale(_bodyText);
    if (relative >= _roomyFrom) return roomy;
    if (relative >= _normalFrom) return normal;
    return compact;
  }
}

/// Entrega o nível de quem ocupa o cartão inteiro.
class SeasonFitBuilder extends StatelessWidget {
  const SeasonFitBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, SeasonFit fit) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => builder(
      context,
      SeasonFit.of(constraints.maxHeight, MediaQuery.textScalerOf(context)),
    ),
  );
}
