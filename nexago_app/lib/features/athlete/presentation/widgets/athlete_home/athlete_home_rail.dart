import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';

/// Espaço entre os cards de uma faixa da Início.
const double kAthleteHomeRailGap = 12;

/// Faixa horizontal da Início: o primeiro card começa na margem da tela, como
/// as outras seções, e a rolagem vai até a borda.
class AthleteHomeRail extends StatelessWidget {
  const AthleteHomeRail({
    super.key,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    this.physics,
  });

  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: physics,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(width: kAthleteHomeRailGap),
        itemBuilder: itemBuilder,
      ),
    );
  }
}
