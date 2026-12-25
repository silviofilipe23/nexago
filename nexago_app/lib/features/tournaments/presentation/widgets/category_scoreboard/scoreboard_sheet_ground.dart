import 'package:flutter/widgets.dart';

import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_body_drag.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_body_sheet_controller.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';

/// O papel da folha, atrás da lista: vai da cabeça ao fundo da tela, tenha a
/// lista quantos jogos tiver.
class ScoreboardSheetGround extends StatelessWidget {
  const ScoreboardSheetGround({super.key, required this.sheet});

  /// Começa por baixo da cabeça, já depois dos cantos redondos dela.
  static const _underHead = ScoreboardMetrics.sheetCorner;

  final ScoreboardSheetController sheet;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sheet,
    builder: (context, _) => Positioned(
      top: sheet.metrics.sheetTop(sheet.sheetOffset) + _underHead,
      left: 0,
      right: 0,
      bottom: 0,
      child: NexaContentWidth(
        child: ColoredBox(color: ScoreboardPalette.of(context).sheet),
      ),
    ),
  );
}

/// O pé da folha: a lista some antes da doca e dali até o fundo da tela é só a
/// cor da folha, sem texto atrás nem abaixo da doca.
class ScoreboardSheetFoot extends StatelessWidget {
  const ScoreboardSheetFoot({super.key, required this.controller});

  static const _fade = ScoreboardMetrics.dockFade;

  /// Cor cheia entre o fim do esmaecimento e o alto da doca.
  static const _solidAboveDock = 4.0;

  /// Respiro entre a última linha e o começo do esmaecimento.
  static const _lastRowGap = 6.0;

  static double heightFor(ScoreboardMetrics metrics) =>
      metrics.bottomCover + _solidAboveDock;

  /// Folga no fim da lista para a última linha ficar inteira à vista.
  static double listClearance(ScoreboardMetrics metrics) =>
      heightFor(metrics) + _lastRowGap;

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final sheet = ScoreboardPalette.of(context).sheet;
    return Column(
      children: [
        IgnorePointer(
          child: SizedBox(
            height: _fade,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [sheet.withValues(alpha: 0), sheet],
                ),
              ),
            ),
          ),
        ),
        // Linha escondida não recebe toque, mas o dedo ainda rola por aqui.
        Expanded(
          child: ScoreboardVerticalDrag(
            controller: controller,
            child: ColoredBox(color: sheet, child: const SizedBox.expand()),
          ),
        ),
      ],
    );
  }
}
