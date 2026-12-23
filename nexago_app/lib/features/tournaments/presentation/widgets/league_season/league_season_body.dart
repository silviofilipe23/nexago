import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_providers.dart';
import '../../../domain/league_season/league_season_view.dart';
import 'season_pager.dart';
import 'season_rail.dart';
import 'season_rank_sheet.dart';
import 'season_rules_sheet.dart';
import 'season_style.dart';
import 'season_top_bar.dart';

/// Para onde o detalhe da liga leva. A tela só avisa; quem navega é a página.
@immutable
class LeagueSeasonBodyCallbacks {
  const LeagueSeasonBodyCallbacks({
    required this.onBack,
    required this.onShare,
    required this.onStageAction,
    required this.onOpenTournament,
    required this.onOpenPodium,
    required this.onOpenTeam,
    required this.onOpenProfile,
    required this.onOpenOrganizer,
  });

  final VoidCallback onBack;
  final VoidCallback onShare;
  final void Function(LeagueStageOpenPage page, LeagueStageAction action)
  onStageAction;
  final ValueChanged<String> onOpenTournament;
  final ValueChanged<String> onOpenPodium;
  final ValueChanged<String> onOpenTeam;
  final ValueChanged<LeagueSeasonRow> onOpenProfile;
  final ValueChanged<String> onOpenOrganizer;
}

/// O detalhe da liga (visual Temporada): a barra, o trilho das etapas, uma
/// página por etapa e o ranking na folha presa embaixo.
///
/// Guarda só o estado de tela: em que página está e se o ranking está aberto.
class LeagueSeasonBody extends ConsumerStatefulWidget {
  const LeagueSeasonBody({
    super.key,
    required this.view,
    required this.callbacks,
  });

  final LeagueSeasonView view;
  final LeagueSeasonBodyCallbacks callbacks;

  @override
  ConsumerState<LeagueSeasonBody> createState() => _LeagueSeasonBodyState();
}

class _LeagueSeasonBodyState extends ConsumerState<LeagueSeasonBody> {
  /// Vão entre a barra e o trilho, e entre o trilho e as páginas.
  static const _gap = 8.0;

  /// Altura da barra do alto antes da primeira medida.
  static const _topBarGuess = 56.0;

  /// A inscrição só é lida para a página aberta e as duas vizinhas.
  static const _offerReach = 1;

  final _rank = SeasonRankSheetController();
  final _topBarKey = GlobalKey();

  late int _index = _clampIndex(widget.view.initialPageIndex);
  PageController? _pages;
  double? _pagesWidth;
  double? _topBarHeight;

  LeagueSeasonView get _view => widget.view;

  @override
  void didUpdateWidget(LeagueSeasonBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Uma etapa pode sumir enquanto a tela está aberta.
    _index = _clampIndex(_index);
  }

  @override
  void dispose() {
    _pages?.dispose();
    _rank.dispose();
    super.dispose();
  }

  int _clampIndex(int index) => index.clamp(0, widget.view.pages.length - 1);

  /// O cartão ocupa uma fração da largura: mudou a largura (rotação, janela
  /// do tablet), muda o controller, na mesma página.
  PageController _pagesFor(double width) {
    final current = _pages;
    if (current != null && _pagesWidth == width) return current;
    final next = PageController(
      initialPage: _index,
      viewportFraction: SeasonPager.viewportFractionFor(width),
    );
    _pages = next;
    _pagesWidth = width;
    if (current != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
    return next;
  }

  void _goTo(int index) {
    final pages = _pages;
    if (pages == null) return;
    unawaited(SeasonPager.goTo(context, pages, _clampIndex(index)));
  }

  void _openRules() {
    unawaited(
      showSeasonRulesSheet(
        context,
        rules: _view.rules,
        onOpenOrganizer: widget.callbacks.onOpenOrganizer,
      ),
    );
  }

  /// A folha do ranking sobe até logo abaixo da barra: a altura dela é medida
  /// depois de desenhada, porque depende da letra do aparelho.
  void _measureTopBar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final height = _topBarKey.currentContext?.size?.height;
      if (height == null || height == _topBarHeight) return;
      setState(() => _topBarHeight = height);
    });
  }

  /// Chave ausente = inscrição ainda carregando.
  Map<String, LeagueStageOfferView> _watchOffers() {
    final categoryId = _view.viewerCategoryId;
    final offers = <String, LeagueStageOfferView>{};
    for (final (i, page) in _view.pages.indexed) {
      if (page is! LeagueStageOpenPage) continue;
      if ((i - _index).abs() > _offerReach) continue;
      final offer = ref.watch(
        leagueStageOfferProvider((
          tournamentId: page.tournamentId,
          categoryId: categoryId,
          stageLabel: page.stageLabel,
        )),
      );
      if (offer case AsyncData(:final value)) offers[page.tournamentId] = value;
    }
    return offers;
  }

  /// [offers] vem lido no `build`: o `ref.watch` não pode ficar dentro do
  /// `LayoutBuilder`.
  Widget _pager(
    double width,
    double bottomPadding,
    Map<String, LeagueStageOfferView> offers,
  ) {
    final callbacks = widget.callbacks;
    return SeasonPager(
      pages: _view.pages,
      controller: _pagesFor(width),
      onPageChanged: (index) => setState(() => _index = index),
      offers: offers,
      bottomInset: seasonRankStripHeight + bottomPadding,
      sport: _view.sport,
      leagueCoverUrl: _view.coverUrl,
      callbacks: SeasonPagerCallbacks(
        onStageAction: callbacks.onStageAction,
        onOpenTournament: callbacks.onOpenTournament,
        onOpenPodium: callbacks.onOpenPodium,
        onOpenTeam: callbacks.onOpenTeam,
        onOpenRanking: _rank.expand,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _measureTopBar();
    final callbacks = widget.callbacks;
    final padding = MediaQuery.paddingOf(context);
    final notice = _view.notice;
    final offers = _watchOffers();

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KeyedSubtree(
              key: _topBarKey,
              child: SeasonTopBar(
                title: _view.title,
                subtitle: _view.subtitle,
                onBack: callbacks.onBack,
                onRules: _openRules,
                onShare: callbacks.onShare,
              ),
            ),
            if (notice != null) _Notice(text: notice),
            const SizedBox(height: _gap),
            SeasonRail(
              marks: _view.marks,
              currentIndex: _index,
              onSelect: _goTo,
            ),
            const SizedBox(height: _gap),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    _pager(constraints.maxWidth, padding.bottom, offers),
              ),
            ),
          ],
        ),
        Positioned.fill(
          child: SeasonRankSheet(
            view: _view,
            controller: _rank,
            topGap: _topBarHeight ?? padding.top + _topBarGuess,
            onOpenRules: _openRules,
            onOpenProfile: callbacks.onOpenProfile,
            onOpenStage: _goTo,
          ),
        ),
      ],
    );
  }
}

/// Aviso de liga fora do ar, logo abaixo da barra.
class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final live = context.themeColors.live;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: live.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: SeasonStyle.text(13, 18, weight: FontWeight.w600, color: live),
      ),
    );
  }
}
