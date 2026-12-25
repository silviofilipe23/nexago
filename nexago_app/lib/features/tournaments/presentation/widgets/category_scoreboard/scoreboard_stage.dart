import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_dots.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_footer.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_geometry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_strip.dart';

/// O palco da tela Placar: o que está em quadra, uma página por jogo.
///
/// Com a folha subindo do meio para o alto, um véu apaga as páginas e a
/// [strip] entra no lugar delas. A barra do topo é do corpo e fica por cima,
/// nos 44 px logo abaixo da área segura.
class ScoreboardStage extends StatelessWidget {
  const ScoreboardStage({
    super.key,
    required this.pages,
    required this.strip,
    required this.metrics,
    required this.offset,
    required this.pageController,
    required this.currentPage,
    required this.semanticsLabel,
    required this.onOpenMatch,
    required this.onToggleFollow,
    required this.onToggleZoom,
    required this.onNextPage,
    required this.onStripTap,
  });

  /// Nunca vazia.
  final List<ScoreboardStagePage> pages;
  final List<ScoreboardStripCard> strip;
  final ScoreboardMetrics metrics;

  /// Rolagem da folha, já presa entre 0 e `metrics.highOffset`.
  final double offset;
  final PageController pageController;
  final int currentPage;
  final String semanticsLabel;

  /// Toque no placar e "Abrir a partida": id da partida.
  final ValueChanged<String> onOpenMatch;
  final ValueChanged<String> onToggleFollow;

  /// Placar grande / diminuir o placar.
  final VoidCallback onToggleZoom;

  /// Passa a página; na página fixada, tira do palco.
  final VoidCallback onNextPage;

  /// Cartão da faixa: id da partida.
  final ValueChanged<String> onStripTap;

  // Quanto a folha andou do meio para o alto em cada troca.
  static const _veilSpeed = 2.4;
  static const _stripStart = 0.38;
  static const _stripFade = 0.3;
  static const _stripRise = 40.0;
  static const _pagesEnd = 0.45;

  // Abaixo da área segura.
  static const _headerTop = 49.0;
  static const _stripTop = 52.0;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    final q = metrics.midToHigh(offset);
    final current = currentPage.clamp(0, pages.length - 1);
    final currentColors = _colorsOf(palette, pages[current]);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticsLabel,
      // A cor da página acesa aparece quando o arraste passa da ponta.
      child: ColoredBox(
        color: currentColors.ground,
        child: LayoutBuilder(
          builder: (_, constraints) {
            final geometry = ScoreboardStageGeometry.resolve(
              metrics: metrics,
              offset: offset,
              width: constraints.maxWidth,
            );
            return Stack(
              children: [
                Positioned.fill(child: _pages(palette, geometry, q)),
                if (pages.length > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: geometry.dotsTop,
                    child: ScoreboardStageDots(
                      count: pages.length,
                      current: current,
                      color: currentColors.ink,
                    ),
                  ),
                if (q > 0) _veil(palette, q),
                if (q > _stripStart) _strip(palette, q),
              ],
            );
          },
        ),
      ),
    );
  }

  ScoreboardStageColors _colorsOf(
    ScoreboardPalette palette,
    ScoreboardStagePage page,
  ) => ScoreboardStageColors.of(palette, isGold: page.isGold);

  /// Escondidas, as páginas continuam montadas: o controlador do corpo
  /// precisa delas para voltar ao jogo do cartão tocado na faixa.
  Widget _pages(
    ScoreboardPalette palette,
    ScoreboardStageGeometry geometry,
    double q,
  ) {
    final isVisible = q <= _pagesEnd;
    return Visibility(
      visible: isVisible,
      maintainState: true,
      maintainAnimation: true,
      maintainSize: true,
      child: PageView.builder(
        controller: pageController,
        itemCount: pages.length,
        itemBuilder: (_, index) => TickerMode(
          enabled: isVisible,
          child: _page(palette, geometry, index),
        ),
      ),
    );
  }

  Widget _page(
    ScoreboardPalette palette,
    ScoreboardStageGeometry geometry,
    int index,
  ) {
    final page = pages[index];
    final colors = _colorsOf(palette, page);
    final step = _stepOf(index);
    void open() => onOpenMatch(page.matchId);
    return ScoreboardStagePageView(
      key: ValueKey('scoreboard-stage-${page.matchId}'),
      page: page,
      colors: colors,
      geometry: geometry,
      headerTop: metrics.topInset + _headerTop,
      onOpen: open,
      footer: ScoreboardStageFooter(
        page: page,
        colors: colors,
        isBig: metrics.hasBigScore ? geometry.isBig : null,
        step: step,
        stepLabel: _stepLabel(step, index),
        onOpen: open,
        onToggleFollow: () => onToggleFollow(page.matchId),
        onToggleZoom: onToggleZoom,
        onStep: onNextPage,
      ),
    );
  }

  ScoreboardStageStep? _stepOf(int index) {
    if (pages[index].isPinned) return ScoreboardStageStep.unpin;
    if (pages.length < 2) return null;
    return index == pages.length - 1
        ? ScoreboardStageStep.backToFirst
        : ScoreboardStageStep.forward;
  }

  String _stepLabel(ScoreboardStageStep? step, int index) {
    if (step == null) return '';
    if (step == ScoreboardStageStep.unpin) {
      final game = pages[index].gameLabel;
      final subject = game.isEmpty ? 'este jogo' : 'o ${game.toLowerCase()}';
      return 'Tirar $subject do palco e voltar ao agora';
    }
    return 'Ir para o ${pages[(index + 1) % pages.length].shortLabel}';
  }

  Widget _veil(ScoreboardPalette palette, double q) => Positioned.fill(
    child: IgnorePointer(
      child: ColoredBox(
        color: palette.ground.withValues(
          alpha: (q * _veilSpeed).clamp(0.0, 1.0),
        ),
      ),
    ),
  );

  Widget _strip(ScoreboardPalette palette, double q) => Positioned(
    left: 0,
    right: 0,
    top: metrics.topInset + _stripTop + (1 - q) * _stripRise,
    child: Opacity(
      opacity: ((q - _stripStart) / _stripFade).clamp(0.0, 1.0),
      child: ScoreboardStageStrip(
        cards: strip,
        palette: palette,
        onTap: onStripTap,
      ),
    ),
  );
}
