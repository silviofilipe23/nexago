import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_clock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_footer.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_geometry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_score.dart';

/// Uma página do palco. O jogo inteiro, do cabeçalho até os botões, é um
/// alvo só que abre a partida; o arraste para o lado passa por ele.
class ScoreboardStagePageView extends StatelessWidget {
  const ScoreboardStagePageView({
    super.key,
    required this.page,
    required this.colors,
    required this.geometry,
    required this.headerTop,
    required this.footer,
    required this.onOpen,
  });

  static const _footerGap = 6.0;

  final ScoreboardStagePage page;
  final ScoreboardStageColors colors;
  final ScoreboardStageGeometry geometry;
  final double headerTop;
  final ScoreboardStageFooter footer;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: colors.ground,
    child: Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: headerTop,
          height: math.max(
            ScoreboardStageHeader.height,
            geometry.footerTop - headerTop - _footerGap,
          ),
          child: Semantics(
            container: true,
            button: true,
            label: page.semanticsLabel,
            onTapHint: 'abrir a partida',
            onTap: onOpen,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onOpen,
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: headerTop,
                    child: ScoreboardStageHeader(page: page, colors: colors),
                  ),
                  Positioned.fill(
                    child: switch (page.kind) {
                      ScoreboardStageKind.score => ScoreboardStageScore(
                        page: page,
                        colors: colors,
                        geometry: geometry,
                      ),
                      ScoreboardStageKind.clock => ScoreboardStageClock(
                        page: page,
                        colors: colors,
                        geometry: geometry,
                      ),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: ScoreboardStageGeometry.sideMargin,
          right: ScoreboardStageGeometry.sideMargin,
          top: geometry.footerTop,
          child: footer,
        ),
      ],
    ),
  );
}
