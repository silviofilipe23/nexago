import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../tournaments/presentation/widgets/tournament_podium/podium_stage_gestures.dart';
import 'public_profile_metrics.dart';
import 'public_profile_palette.dart';
import 'public_profile_sheet_controller.dart';

/// Fundo da folha: elevado, com os cantos do alto arredondados.
class PublicProfileSheetGround extends StatelessWidget {
  const PublicProfileSheetGround({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    const corners = BorderRadius.vertical(
      top: Radius.circular(PublicProfileMetrics.sheetCorner),
    );
    // Um fio de luz na borda do alto, seguindo os cantos.
    return DecoratedBox(
      decoration:
          BoxDecoration(color: palette.sheetEdge, borderRadius: corners),
      child: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: DecoratedBox(
          decoration: BoxDecoration(color: palette.sheet, borderRadius: corners),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Alça e abas: arrastar para cima ou para baixo move a folha, e para o lado
/// troca de aba.
class PublicProfileSheetHead extends StatelessWidget {
  const PublicProfileSheetHead({
    super.key,
    required this.sheet,
    required this.onSwipe,
    required this.tabBar,
  });

  /// Quanto o alvo da alça passa do alto da folha: o traço tem 5, o dedo 44.
  static const double handleReach = 18;

  final PublicProfileSheetController sheet;
  final ValueChanged<int> onSwipe;
  final Widget tabBar;

  @override
  Widget build(BuildContext context) => PodiumStageGestures(
        controller: sheet.scroll,
        onSwipe: onSwipe,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: _Handle(sheet: sheet)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: tabBar,
            ),
          ],
        ),
      );
}

class _Handle extends StatelessWidget {
  const _Handle({required this.sheet});

  final PublicProfileSheetController sheet;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: sheet.raised,
        builder: (_, raised, child) => Semantics(
          container: true,
          button: true,
          expanded: raised,
          label: raised ? 'Recolher detalhes' : 'Expandir detalhes',
          onTap: sheet.toggle,
          child: child,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: sheet.toggle,
          child: SizedBox(
            width: 100,
            height: 44,
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.only(
                  top: PublicProfileSheetHead.handleReach + 9,
                ),
                width: 38,
                height: 5,
                decoration: ShapeDecoration(
                  color: PublicProfilePalette.of(context).handle,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Sombra sob as abas quando há conteúdo passando por baixo delas.
class PublicProfileContentShade extends StatelessWidget {
  const PublicProfileContentShade({super.key, required this.sheet});

  static const double height = 16;

  final PublicProfileSheetController sheet;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: sheet.scroll,
          builder: (_, child) =>
              Visibility(visible: sheet.contentOffset > 4, child: child!),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  PublicProfilePalette.of(context).contentShade,
                  PublicProfilePalette.of(context)
                      .contentShade
                      .withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      );
}
