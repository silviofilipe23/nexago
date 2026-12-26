import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/system_ui_overlay_style.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import '../../../domain/team_profile/team_public_profile_logic.dart';
import '../../../domain/team_profile/team_public_profile_models.dart';
import '../../widgets/groups_deck/groups_deck_atoms.dart'
    show GroupsDeckTextScale;
import '../../widgets/tournament_podium/podium_stage_gestures.dart';
import '../../widgets/tournament_poster/poster_atoms.dart';
import 'team_profile_dock.dart';
import 'team_profile_head_to_head_tab.dart';
import 'team_profile_history_tab.dart';
import 'team_profile_metrics.dart';
import 'team_profile_overview_tab.dart';
import 'team_profile_palette.dart';
import 'team_profile_sheet_controller.dart';
import 'team_profile_stage.dart';
import 'team_profile_tab_bar.dart';
import 'team_profile_tab_deck.dart';

/// O perfil da equipe montado: a capa parada no fundo, a folha que sobe por
/// cima dela, o Voltar e a doca presos.
///
/// Guarda só a aba, a folha e se está atualizando; os dados vêm prontos.
class TeamProfileBody extends StatefulWidget {
  const TeamProfileBody({
    super.key,
    required this.profile,
    required this.history,
    required this.isFollowing,
    required this.onFollowStateChanged,
    required this.onBack,
    required this.onShare,
    required this.onRefresh,
  });

  final TeamPublicProfile profile;
  final TeamProfileHistoryView history;
  final bool isFollowing;
  final VoidCallback onFollowStateChanged;
  final VoidCallback onBack;

  /// Nulo quando não há o que compartilhar.
  final VoidCallback? onShare;
  final Future<void> Function() onRefresh;

  @override
  State<TeamProfileBody> createState() => _TeamProfileBodyState();
}

class _TeamProfileBodyState extends State<TeamProfileBody> {
  /// Quanto puxar além do repouso para atualizar.
  static const double _refreshPull = 50;

  /// Fonte do sistema até aqui; além disso as linhas perdem o desenho.
  static const double _maxTextScale = 1.3;

  final _sheet = TeamProfileSheetController();

  TeamProfileTab _tab = TeamProfileTab.overview;
  bool _isRefreshing = false;

  /// O dedo está na tela: soltar além de [_refreshPull] atualiza.
  bool _isDragging = false;

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  void _select(TeamProfileTab tab) {
    if (tab != _tab) setState(() => _tab = tab);
    _sheet.showContentStart();
  }

  /// Deslize lateral sobre as abas: 1 = próxima, -1 = anterior.
  void _step(int direction) {
    final next = _tab.index + direction;
    if (next < 0 || next >= TeamProfileTab.values.length) return;
    _select(TeamProfileTab.values[next]);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    switch (notification) {
      case ScrollStartNotification(:final dragDetails):
        _isDragging = dragDetails != null;
      case ScrollUpdateNotification(:final dragDetails):
        if (_isDragging && dragDetails == null) _onRelease();
      case ScrollEndNotification():
        if (_isDragging) _onRelease();
    }
    return false;
  }

  void _onRelease() {
    _isDragging = false;
    if (_sheet.pull >= _refreshPull) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    unawaited(HapticFeedback.lightImpact());
    try {
      await widget.onRefresh();
    } catch (_) {
      // Quem falhou mostra o próprio erro na tela.
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _sheet.reduceMotion = MediaQuery.disableAnimationsOf(context);
    // O alto da tela é sempre a capa, escura: hora e bateria em branco.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(Brightness.dark).copyWith(
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      // Desenhado e aprovado nos tamanhos finais: fora da redução de 90%.
      child: GroupsDeckTextScale(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: LayoutBuilder(builder: _layout),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final insets = MediaQuery.viewPaddingOf(context);
    final metrics = TeamProfileMetrics(
      width: constraints.maxWidth,
      height: constraints.maxHeight,
      safeTop: insets.top,
      safeBottom: insets.bottom,
    );
    _sheet.updateRange(metrics.range);

    return Stack(
      children: [
        Positioned.fill(
          child: PodiumStageGestures(
            controller: _sheet.scroll,
            onSwipe: (_) {},
            child: _stage(metrics),
          ),
        ),
        _followSheet(
          top: metrics.restTop,
          height: metrics.height,
          child: const IgnorePointer(child: _SheetGround()),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: metrics.expandedTop + TeamProfileMetrics.headHeight,
          bottom: 0,
          child: _content(metrics),
        ),
        _followSheet(
          top: metrics.restTop - _SheetHead.handleReach,
          height: TeamProfileMetrics.headHeight + _SheetHead.handleReach,
          child: PodiumStageGestures(
            controller: _sheet.scroll,
            onSwipe: _step,
            child: _SheetHead(sheet: _sheet, tab: _tab, onSelect: _select),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: metrics.expandedTop + TeamProfileMetrics.headHeight,
          height: 18,
          child: _ContentShade(sheet: _sheet),
        ),
        Positioned(
          left: 16,
          top: metrics.barTop,
          child: _BackButton(onTap: widget.onBack),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: TeamProfileDock(
            profile: widget.profile,
            isFollowing: widget.isFollowing,
            onFollowStateChanged: widget.onFollowStateChanged,
            onShare: widget.onShare,
            metrics: metrics,
          ),
        ),
      ],
    );
  }

  Widget _stage(TeamProfileMetrics metrics) {
    final profile = widget.profile;
    final sport = teamProfileHeaderSportLabel(profile);
    return TeamProfileStage(
      content: TeamProfileStageContent(
        name: teamProfileDisplayName(
          team: profile.team,
          player1: profile.player1,
          player2: profile.player2,
        ),
        sport: sport == '—' ? '' : sport,
        tags: teamProfileStageTags(profile),
        rank: profile.ranking.hasRank ? profile.ranking.rank : null,
        art: teamProfileCoverArt(profile),
      ),
      metrics: metrics,
      sheet: _sheet,
      isRefreshing: _isRefreshing,
    );
  }

  /// Preso à folha: sobe e desce com ela, sem refazer o [child].
  Widget _followSheet({
    required double top,
    required double height,
    required Widget child,
  }) => AnimatedBuilder(
    animation: _sheet.scroll,
    builder: (_, child) => Positioned(
      left: 0,
      right: 0,
      top: top - _sheet.lift,
      height: height,
      child: child!,
    ),
    child: child,
  );

  /// A rolagem única. Começa por um vão do tamanho do curso da folha: é ele
  /// que, rolando, traz a folha para cima.
  Widget _content(TeamProfileMetrics metrics) => ScrollConfiguration(
    // O esticão do Android deformaria a lista e não a folha.
    behavior: ScrollConfiguration.of(
      context,
    ).copyWith(overscroll: false, scrollbars: false),
    child: NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: SingleChildScrollView(
        controller: _sheet.scroll,
        physics: _sheet.physics,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: metrics.range),
            ConstrainedBox(
              // Com pouco conteúdo a folha ainda precisa chegar ao alto.
              constraints: BoxConstraints(minHeight: metrics.contentHeight),
              child: TeamProfileTabDeck(
                selected: _tab,
                onSelect: _select,
                child: Padding(
                  padding: EdgeInsets.only(bottom: metrics.dockHeight),
                  child: _tabContent(),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _tabContent() => switch (_tab) {
    TeamProfileTab.overview => TeamProfileOverviewTab(
      profile: widget.profile,
      history: widget.history,
      onOpenHistory: () => _select(TeamProfileTab.history),
    ),
    TeamProfileTab.history => TeamProfileHistoryTab(history: widget.history),
    TeamProfileTab.headToHead => TeamProfileHeadToHeadTab(
      history: widget.history,
    ),
  };
}

class _SheetGround extends StatelessWidget {
  const _SheetGround();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: TeamProfilePalette.of(context).sheet,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(TeamProfileMetrics.sheetCorner),
      ),
    ),
  );
}

/// Puxador e abas.
class _SheetHead extends StatelessWidget {
  const _SheetHead({
    required this.sheet,
    required this.tab,
    required this.onSelect,
  });

  /// Quanto o alvo do puxador passa do alto da folha: o traço tem 5, o dedo 44.
  static const double handleReach = 20;

  final TeamProfileSheetController sheet;
  final TeamProfileTab tab;
  final ValueChanged<TeamProfileTab> onSelect;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(child: _Handle(sheet: sheet)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TeamProfileTabBar(selected: tab, onSelect: onSelect),
      ),
    ],
  );
}

class _Handle extends StatelessWidget {
  const _Handle({required this.sheet});

  final TeamProfileSheetController sheet;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: sheet.scroll,
    builder: (_, child) => Semantics(
      container: true,
      button: true,
      expanded: sheet.isExpanded,
      label: sheet.isExpanded ? 'Recolher detalhes' : 'Expandir detalhes',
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
            margin: const EdgeInsets.only(top: _SheetHead.handleReach + 8),
            width: 40,
            height: 5,
            decoration: ShapeDecoration(
              color: TeamProfilePalette.of(context).handle,
              shape: const StadiumBorder(),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Sombra sob as abas quando há conteúdo passando por baixo delas.
class _ContentShade extends StatelessWidget {
  const _ContentShade({required this.sheet});

  final TeamProfileSheetController sheet;

  @override
  Widget build(BuildContext context) {
    final color = TeamProfilePalette.of(context).sheet;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: sheet.scroll,
        builder: (_, child) =>
            Visibility(visible: sheet.contentOffset > 4, child: child!),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color, color.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  static const double _blur = 18;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Voltar',
    excludeFromSemantics: true,
    child: PosterPressable(
      semanticLabel: 'Voltar',
      onTap: onTap,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: _blur, sigmaY: _blur),
          child: const ColoredBox(
            color: TeamProfileStageColors.glass,
            child: SizedBox.square(
              dimension: TeamProfileMetrics.barHeight,
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 19,
                color: TeamProfileStageColors.ink,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
