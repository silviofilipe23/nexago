import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/league_season/league_season_view.dart';
import 'season_final_page.dart';
import 'season_stage_finished_page.dart';
import 'season_stage_open_page.dart';
import 'season_stage_planned_page.dart';

/// Para onde os toques das páginas vão.
@immutable
class SeasonPagerCallbacks {
  const SeasonPagerCallbacks({
    required this.onStageAction,
    required this.onOpenTournament,
    required this.onOpenPodium,
    required this.onOpenTeam,
    required this.onOpenRanking,
  });

  final void Function(LeagueStageOpenPage page, LeagueStageAction action)
  onStageAction;
  final ValueChanged<String> onOpenTournament;
  final ValueChanged<String> onOpenPodium;
  final ValueChanged<String> onOpenTeam;
  final VoidCallback onOpenRanking;
}

/// Carrossel da temporada: uma página por etapa, com as vizinhas apagadas nas
/// bordas. Tocar numa vizinha leva até ela.
///
/// A largura da página é do [controller]: crie-o com
/// `viewportFraction: SeasonPager.viewportFractionFor(larguraDaTela)`.
class SeasonPager extends StatelessWidget {
  const SeasonPager({
    super.key,
    required this.pages,
    required this.controller,
    required this.onPageChanged,
    required this.offers,
    required this.bottomInset,
    required this.callbacks,
    required this.sport,
    this.leagueCoverUrl,
  });

  static const double _gap = 8;

  /// Do lado da tela ao cartão atual.
  static const double _sideMargin = 24;

  /// Num tablet o cartão para aqui e as vizinhas aparecem mais.
  static const double _maxCardWidth = 480;

  /// Numa tela alta o cartão para aqui, encostado no trilho, em vez de abrir
  /// um vazio no meio do conteúdo.
  static const double _maxCardHeight = 700;

  /// Entre o pé do cartão e a faixa do ranking.
  static const double _bottomGap = 12;
  static const double _neighborOpacity = 0.5;
  static const Duration _turnDuration = Duration(milliseconds: 280);
  static const Curve _turnCurve = Cubic(0.2, 0.8, 0.2, 1);

  final List<LeagueSeasonPage> pages;
  final PageController controller;
  final ValueChanged<int> onPageChanged;

  /// Por `tournamentId` da [LeagueStageOpenPage]; sem a chave, a oferta ainda
  /// está carregando.
  final Map<String, LeagueStageOfferView> offers;

  /// Espaço que a faixa do ranking ocupa embaixo.
  final double bottomInset;
  final SeasonPagerCallbacks callbacks;

  /// Esporte da liga, para a arte das páginas sem torneio.
  final String sport;
  final String? leagueCoverUrl;

  /// Fração da tela por página, com o vão: 350 de 390 no aparelho comum.
  static double viewportFractionFor(double width) {
    if (width <= _sideMargin * 2) return 1;
    final card = math.min(width - _sideMargin * 2, _maxCardWidth);
    return (card + _gap) / width;
  }

  /// Vai à página [index] com o mesmo movimento do toque na vizinha; sem
  /// animação quando o aparelho pede menos movimento.
  static Future<void> goTo(
    BuildContext context,
    PageController controller,
    int index,
  ) async {
    if (!controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(index);
      return;
    }
    await controller.animateToPage(
      index,
      duration: _turnDuration,
      curve: _turnCurve,
    );
  }

  double get _position {
    if (!controller.hasClients) return controller.initialPage.toDouble();
    final position = controller.position;
    if (!position.hasContentDimensions) {
      return controller.initialPage.toDouble();
    }
    return controller.page ?? controller.initialPage.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset + _bottomGap),
      child: PageView.builder(
        controller: controller,
        onPageChanged: onPageChanged,
        itemCount: pages.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: _gap / 2),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: _maxCardHeight),
              child: SizedBox.expand(child: _slot(context, index)),
            ),
          ),
        ),
      ),
    );
  }

  /// A página [index], apagada e só com o toque de "vir para cá" quando não é
  /// a atual.
  Widget _slot(BuildContext context, int index) {
    return AnimatedBuilder(
      animation: controller,
      child: _page(pages[index]),
      builder: (context, child) {
        final distance = math.min(1.0, (_position - index).abs());
        final isCurrent = distance < 0.5;
        return Opacity(
          opacity: 1 - (1 - _neighborOpacity) * distance,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: isCurrent ? null : () => goTo(context, controller, index),
            child: IgnorePointer(
              ignoring: !isCurrent,
              child: ExcludeSemantics(excluding: !isCurrent, child: child),
            ),
          ),
        );
      },
    );
  }

  Widget _page(LeagueSeasonPage page) => switch (page) {
    LeagueStageOpenPage() => SeasonStageOpenPage(
      page: page,
      offer: offers[page.tournamentId],
      onAction: (action) => callbacks.onStageAction(page, action),
      onOpenTournament: callbacks.onOpenTournament,
    ),
    LeagueStageFinishedPage() => SeasonStageFinishedPage(
      page: page,
      onOpenPodium: callbacks.onOpenPodium,
      onOpenTournament: callbacks.onOpenTournament,
      onOpenTeam: callbacks.onOpenTeam,
    ),
    LeagueStagePlannedPage() => SeasonStagePlannedPage(
      page: page,
      sport: sport,
    ),
    LeagueFinalPage() => SeasonFinalPage(
      page: page,
      sport: sport,
      leagueCoverUrl: leagueCoverUrl,
      onOpenRanking: callbacks.onOpenRanking,
      onOpenTournament: callbacks.onOpenTournament,
    ),
  };
}
