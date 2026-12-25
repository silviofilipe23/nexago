import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/tournament_groups_deck_logic.dart';
import 'groups_deck_atoms.dart';
import 'groups_deck_page_view.dart';
import 'groups_deck_rail.dart';

/// A fase de grupos no desenho "Deslize": um grupo por página, deslizando
/// para o lado, com o trilho das letras no pé da tela.
///
/// Ocupa todo o espaço que recebe, até a borda de baixo: o trilho flutua
/// sobre o fim da página, acima da área segura.
class TournamentGroupsDeck extends StatefulWidget {
  const TournamentGroupsDeck({
    super.key,
    required this.view,
    required this.athleteTeamIds,
    required this.onOpenMatch,
    this.unitSingular = 'dupla',
    this.now,
  });

  final GroupsDeckView view;
  final Set<String> athleteTeamIds;
  final ValueChanged<String> onOpenMatch;
  final String unitSingular;

  /// Relógio fixo, para teste. Na tela é o de agora.
  final DateTime? now;

  @override
  State<TournamentGroupsDeck> createState() => _TournamentGroupsDeckState();
}

class _TournamentGroupsDeckState extends State<TournamentGroupsDeck>
    with SingleTickerProviderStateMixin {
  late final PageController _pager = PageController(
    initialPage: widget.view.initialPage,
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final Animation<double> _pulseCurve = CurvedAnimation(
    parent: _pulse,
    curve: Curves.easeInOut,
  );
  final _scrolls = <String, ScrollController>{};

  GroupsDeckLens _lens = GroupsDeckLens.campaign;
  String _expandedTeamId = '';
  int _page = 0;

  /// Depois que o atleta escolhe um grupo, a tela não o tira de lá.
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _page = widget.view.initialPage;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(TournamentGroupsDeck old) {
    super.didUpdateWidget(old);
    _syncPulse();
    final pages = widget.view.pages;
    final known = {for (final page in pages) page.poolId};
    _scrolls.removeWhere((poolId, controller) {
      if (known.contains(poolId)) return false;
      controller.dispose();
      return true;
    });
    // As duplas do atleta chegam depois das partidas: quando o grupo dele
    // aparece, a tela vai para lá, a não ser que ele já tenha escolhido outro.
    final target = widget.view.initialPage;
    if (!_touched && target != old.view.initialPage && target != _page) {
      _page = target;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pager.hasClients) _pager.jumpToPage(target);
      });
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    _pulse.dispose();
    for (final controller in _scrolls.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// O pulso só roda com alguém em quadra, e nunca com animações reduzidas.
  void _syncPulse() {
    final live = widget.view.pages.any((page) => page.isLive);
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (live && !calm) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else if (_pulse.isAnimating || _pulse.value != 0) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  ScrollController _scrollOf(String poolId) =>
      _scrolls.putIfAbsent(poolId, ScrollController.new);

  void _select(int index) {
    _touched = true;
    final calm = MediaQuery.disableAnimationsOf(context);
    if (index == _page) {
      // Tocar na letra em que já se está volta a página ao topo, como numa
      // aba de app.
      final scroll = _scrolls[widget.view.pages[index].poolId];
      if (scroll == null || !scroll.hasClients) return;
      if (calm) {
        scroll.jumpTo(0);
      } else {
        scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    HapticFeedback.selectionClick();
    if (calm) {
      _pager.jumpToPage(index);
    } else {
      _pager.animateToPage(
        index,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      GroupsDeckTextScale(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final view = widget.view;
    final palette = GroupsDeckPalette.of(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final railBottom = math.max(safeBottom, 12.0);
    final now = widget.now ?? DateTime.now();
    // Um grupo só não tem para onde deslizar: o trilho sai e a página ganha o
    // espaço dele.
    final showRail = view.pages.length > 1;

    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollStartNotification>(
            onNotification: (notification) {
              // Arrastar a página com o dedo também é escolher um grupo.
              if (notification.dragDetails != null &&
                  notification.metrics.axis == Axis.horizontal) {
                _touched = true;
              }
              return false;
            },
            child: PageView.builder(
              controller: _pager,
              itemCount: view.pages.length,
              onPageChanged: (index) {
                if (_touched) HapticFeedback.selectionClick();
                setState(() => _page = index);
              },
              itemBuilder: (context, index) {
                final page = view.pages[index];
                return GroupsDeckPageView(
                  key: ValueKey(page.poolId),
                  page: page,
                  shortNames: view.shortNames,
                  athleteTeamIds: widget.athleteTeamIds,
                  lens: _lens,
                  onLens: (lens) {
                    if (lens == _lens) return;
                    HapticFeedback.selectionClick();
                    setState(() => _lens = lens);
                  },
                  expandedTeamId: _expandedTeamId,
                  onToggleTeam: (teamId) => setState(
                    () => _expandedTeamId =
                        _expandedTeamId == teamId ? '' : teamId,
                  ),
                  onOpenMatch: widget.onOpenMatch,
                  pulse: _pulseCurve,
                  scrollController: _scrollOf(page.poolId),
                  bottomInset: showRail
                      ? railBottom + GroupsDeckRail.height + 38
                      : railBottom + 24,
                  unitSingular: widget.unitSingular,
                  now: now,
                );
              },
            ),
          ),
        ),
        // O fim da página some sob o trilho, em vez de ser cortado por ele.
        if (showRail)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: railBottom + GroupsDeckRail.height + 18,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      palette.canvas.withValues(alpha: 0),
                      palette.canvas.withValues(alpha: 0.94),
                      palette.canvas,
                    ],
                    stops: const [0, 0.35, 0.62],
                  ),
                ),
              ),
            ),
          ),
        if (showRail)
          Positioned(
            left: 12,
            right: 12,
            bottom: railBottom,
            child: GroupsDeckRail(
              pages: view.pages,
              pager: _pager,
              initialPage: view.initialPage,
              myPage: view.myPage,
              onSelect: _select,
              pulse: _pulseCurve,
            ),
          ),
      ],
    );
  }
}
