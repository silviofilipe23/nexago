import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../athlete/domain/athlete_podiums.dart';
import '../../athlete/domain/athlete_public_profile_providers.dart';
import '../../organizer/domain/tournament_staff/my_tournament_staff_providers.dart';
import '../../organizer/domain/tournament_staff/tournament_staff_models.dart';
import '../../organizer/presentation/category_ops/organizer_tournament_navigation.dart';
import '../../ranking/domain/ranking_providers.dart';
import '../data/my_tournament_registrations_repository.dart';
import '../data/tournament_partner_invite_service.dart';
import '../domain/athlete_tournament_day_logic.dart';
import '../domain/athlete_tournament_day_providers.dart';
import '../domain/my_tournaments_agenda.dart';
import '../domain/my_tournaments_logic.dart';
import '../domain/my_tournaments_models.dart';
import '../domain/my_tournaments_providers.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_registration_navigation.dart';
import 'widgets/my_tournaments/my_tournaments_dock.dart';
import 'widgets/my_tournaments/my_tournaments_rows.dart';
import 'widgets/my_tournaments/my_tournaments_sheet.dart';
import 'widgets/my_tournaments/my_tournaments_stage.dart';
import 'widgets/my_tournaments/my_tournaments_stage_scene.dart';
import 'widgets/my_tournaments/my_tournaments_style.dart';

/// Meus torneios: o palco diz o que importa agora; abaixo, o que pede ação e
/// o resto da agenda. "Em andamento | Histórico" flutua na base.
class MyTournamentsPage extends ConsumerStatefulWidget {
  const MyTournamentsPage({super.key});

  @override
  ConsumerState<MyTournamentsPage> createState() => _MyTournamentsPageState();
}

class _MyTournamentsPageState extends ConsumerState<MyTournamentsPage>
    with SingleTickerProviderStateMixin {
  MyTournamentsTab _tab = MyTournamentsTab.ongoing;

  /// 0 em "Em andamento", 1 em "Histórico"; o polegar e as listas seguem.
  late final AnimationController _position = AnimationController(vsync: this);
  final _scroll = ScrollController();
  final _openRow = ValueNotifier<String?>(null);

  bool _searching = false;
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  String _query = '';

  /// Inscrição com cancelamento em curso.
  String? _cancellingId;

  /// Último estado recebido: segura a tela enquanto as inscrições recarregam.
  MyTournamentsPageState? _last;

  @override
  void dispose() {
    _position.dispose();
    _scroll.dispose();
    _openRow.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ── Navegação ─────────────────────────────────────────────────────────────

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.discover);
    }
  }

  void _resume(MyTournamentEnrollment e) =>
      navigateFromMyTournamentRegistration(context, e.registration);

  void _openTournament(String tournamentId) => context.pushNamed(
    AppRouteNames.tournamentDetail,
    pathParameters: {'tournamentId': tournamentId.trim()},
  );

  void _explore() => context.pushNamed(AppRouteNames.tournamentDiscoveryList);

  void _openMatch(MyMatchDay day) => context.pushNamed(
    AppRouteNames.publicMatchLive,
    pathParameters: {
      'tournamentId': day.tournamentId.trim(),
      'matchId': day.matchId.trim(),
    },
  );

  Future<void> _openStaff(List<MyTournamentStaffEntry> entries) async {
    final entry = entries.length == 1
        ? entries.single
        : await showMyTournamentsStaffSheet(context, entries: entries);
    if (entry == null || !mounted) return;
    final router = GoRouter.of(context);
    if (entry.role == TournamentStaffRole.scorer) {
      pushOrganizerTournamentOperations(
        router,
        tournamentId: entry.tournamentId,
      );
    } else {
      pushOrganizerTournamentDetail(router, entry.tournamentId);
    }
  }

  // ── Abas e busca ──────────────────────────────────────────────────────────

  void _select(MyTournamentsTab tab) {
    _openRow.value = null;
    final target = tab == MyTournamentsTab.ongoing ? 0.0 : 1.0;
    final motion = myTournamentsMotion(context, 480);
    if (motion == Duration.zero) {
      _position.value = target;
    } else {
      _position.animateTo(
        target,
        duration: motion,
        curve: MyTournamentsMetrics.ease,
      );
    }
    if (tab == _tab) return;
    setState(() => _tab = tab);
    _toTop();
  }

  void _toTop() {
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
  }

  void _startSearch() {
    _openRow.value = null;
    _toTop();
    setState(() => _searching = true);
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    _searchController.clear();
    _toTop();
    setState(() {
      _searching = false;
      _query = '';
    });
  }

  // ── Cancelamento ──────────────────────────────────────────────────────────

  Future<void> _showActions(
    MyTournamentEnrollment e, {
    bool confirmCancel = false,
  }) async {
    HapticFeedback.selectionClick();
    final result = await showMyTournamentsActionsSheet(
      context,
      enrollment: e,
      confirmCancel: confirmCancel,
    );
    if (!mounted) return;
    switch (result) {
      case MyTournamentsSheetResult.open:
        _openTournament(e.tournamentId);
      case MyTournamentsSheetResult.cancel:
        await _cancel(e);
      case null:
        break;
    }
  }

  Future<void> _cancel(MyTournamentEnrollment e) async {
    if (_cancellingId != null || !e.canCancelRegistration) return;
    final id = e.registration.registrationId;
    setState(() => _cancellingId = id);
    try {
      await ref
          .read(tournamentPartnerInviteServiceProvider)
          .cancelRegistration(id);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      showAppSnackBar(context, 'Inscrição cancelada.');
      ref.invalidate(myTournamentRegistrationsProvider);
      // A linha segue apagada até a lista nova chegar, já sem ela. Se a
      // recarga falhar, quem avisa é o estado de erro da tela.
      try {
        await ref.read(myTournamentRegistrationsProvider.future);
      } catch (_) {}
    } on TournamentPartnerInviteException catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, error.message, isError: true);
    } finally {
      if (mounted) setState(() => _cancellingId = null);
    }
  }

  void _retry() {
    ref.invalidate(myTournamentRegistrationsProvider);
    ref.invalidate(myTournamentsPageStateProvider);
  }

  // ── Dados ─────────────────────────────────────────────────────────────────

  MyMatchDay? _watchMatchDay(DateTime now) {
    // Acabou a chamada: o contexto do dia é leitura única e ainda apontaria
    // a partida que terminou como a próxima.
    ref.listen(athleteCourtCallMatchProvider, (previous, next) {
      if (previous?.valueOrNull != null &&
          next.hasValue &&
          next.valueOrNull == null) {
        ref.invalidate(athleteEventDayContextProvider);
      }
    });
    final call = ref.watch(athleteCourtCallMatchProvider).valueOrNull;
    final upcoming = ref.watch(athleteNextMatchProvider).valueOrNull;
    final AthleteNextMatch? next = [
      call,
      upcoming,
    ].where((m) => m != null && !m.match.isCompleted).firstOrNull;
    if (next == null) return null;
    final day = ref.watch(athleteEventDayContextProvider).valueOrNull;
    return buildMyMatchDay(
      next: next,
      registrations: [
        for (final e in _last?.enrollments ?? const <MyTournamentEnrollment>[])
          e.registration,
      ],
      matches: day?.matchesByTournament[next.tournamentId] ?? const [],
      now: now,
    );
  }

  /// Só quando o histórico (ou a busca, que o inclui) está à vista.
  List<AthletePodium> _watchPodiums(bool needed) {
    if (!needed) return const [];
    final uid = ref.watch(authProvider).valueOrNull?.uid ?? '';
    if (uid.isEmpty) return const [];
    return ref.watch(athletePodiumsProvider(uid)).valueOrNull ?? const [];
  }

  MyTournamentsStageScene _scene({
    required MyTournamentsPageState? state,
    required bool failed,
    required MyTournamentsAgenda agenda,
    required MyMatchDay? day,
    required List<AthletePodium> podiums,
    required DateTime now,
  }) {
    if (_searching) return const MyTournamentsSearchScene();
    if (failed) {
      return MyTournamentsMessageScene(
        phase: 'error',
        title: 'Não foi possível carregar',
        actionLabel: 'Tentar de novo',
        onAction: _retry,
      );
    }
    if (state == null) return const MyTournamentsLoadingScene();

    if (_tab == MyTournamentsTab.completed) {
      final points =
          ref.watch(competeHubUserRankingProvider).valueOrNull?.points ?? 0;
      if (state.completedCount == 0 && points == 0) {
        return const MyTournamentsMessageScene(
          phase: 'noHistory',
          title: 'Seu histórico começa aqui',
        );
      }
      return MyTournamentsTotalsScene(
        points: points,
        completedCount: state.completedCount,
        titles: podiums.where((p) => p.place == 1).length,
        podiums: podiums.length,
      );
    }

    if (day != null) {
      return MyTournamentsMatchScene(
        day: day,
        onOpenMatch: () => _openMatch(day),
        onOpenTournament: () => _openTournament(day.tournamentId),
      );
    }
    final next = agenda.next;
    if (next == null) {
      return MyTournamentsMessageScene(
        phase: 'empty',
        title: 'Nenhum torneio marcado',
        actionLabel: 'Explorar torneios',
        onAction: _explore,
      );
    }
    final listed = agenda.needsYou.contains(next);
    return MyTournamentsCountdownScene(
      enrollment: next,
      days: myTournamentDaysUntil(next, now),
      onOpen: () => _openTournament(next.tournamentId),
      onMore: next.canCancelRegistration && !listed && _cancellingId == null
          ? () => _showActions(next)
          : null,
    );
  }

  // ── Tela ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final pageAsync = ref.watch(myTournamentsPageStateProvider);
    if (pageAsync.hasValue) _last = pageAsync.value;
    final failed = pageAsync.hasError && !pageAsync.isLoading;
    final state = failed ? null : _last;
    final now = ref.watch(myTournamentsClockProvider)();

    final split = splitMyTournamentEnrollments(state?.enrollments ?? const []);
    final day = _watchMatchDay(now);
    final agenda = buildMyTournamentsAgenda(
      split.ongoing,
      now: now,
      stageRegistrationId: day?.registrationId,
    );
    final completed = sortCompletedEnrollments(split.completed);
    final podiums = _watchPodiums(
      completed.isNotEmpty &&
          (_searching || _tab == MyTournamentsTab.completed),
    );
    final scene = _scene(
      state: state,
      failed: failed,
      agenda: agenda,
      day: day,
      podiums: podiums,
      now: now,
    );
    final staff =
        ref.watch(myTournamentStaffEntriesProvider).valueOrNull ?? const [];

    final darkIcons = scene.skin(colors).darkStatusIcons;
    final navIcons = colors.isDark ? Brightness.light : Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: darkIcons ? Brightness.dark : Brightness.light,
        statusBarBrightness: darkIcons ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: colors.canvas,
        systemNavigationBarIconBrightness: navIcons,
      ),
      child: PopScope(
        canPop: !_searching,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closeSearch();
        },
        child: Scaffold(
          backgroundColor: colors.canvas,
          body: MediaQuery.withClampedTextScaling(
            maxScaleFactor: MyTournamentsMetrics.maxTextScale,
            child: NexaReadableInset(
              builder: (context, inset) {
                final width = MediaQuery.sizeOf(context).width - 2 * inset;
                return Stack(
                  children: [
                    CustomScrollView(
                      controller: _scroll,
                      physics: const ClampingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        MyTournamentsStage(
                          scene: scene,
                          inset: inset,
                          width: width,
                          onBack: _back,
                          onSearch: _startSearch,
                          searchController: _searchController,
                          searchFocus: _searchFocus,
                          onSearchChanged: (q) => setState(() => _query = q),
                          onSearchClose: _closeSearch,
                        ),
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            inset,
                            0,
                            inset,
                            _bottomGap(context),
                          ),
                          sliver: SliverToBoxAdapter(
                            child: _searching
                                ? _results(state, completed, podiums)
                                : _panels(
                                    width: width,
                                    ongoing: _ongoingPanel(
                                      state: state,
                                      failed: failed,
                                      agenda: agenda,
                                      staff: staff,
                                    ),
                                    completed: _historyPanel(
                                      state: state,
                                      failed: failed,
                                      completed: completed,
                                      podiums: podiums,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: MyTournamentsDock(
                        position: _position,
                        selected: _tab,
                        ongoingCount: state?.ongoingCount,
                        completedCount: state?.completedCount,
                        live: day?.isCourtCall ?? false,
                        hidden: _searching,
                        onSelect: _select,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// O fim da lista para acima do segmentado (ou do rodapé, na busca).
  double _bottomGap(BuildContext context) => _searching
      ? math.max(MediaQuery.viewPaddingOf(context).bottom, 16) + 16
      : MyTournamentsMetrics.dockBottom(context) +
            MyTournamentsMetrics.dockHeight +
            42;

  /// As duas listas lado a lado; a de fora só existe durante a passagem.
  Widget _panels({
    required double width,
    required Widget ongoing,
    required Widget completed,
  }) => AnimatedBuilder(
    animation: _position,
    builder: (context, _) {
      final t = _position.value;
      return ClipRect(
        child: Stack(
          children: [
            if (t < 1)
              Transform.translate(
                offset: Offset(-t * width, 0),
                child: ongoing,
              ),
            if (t > 0)
              Transform.translate(
                offset: Offset((1 - t) * width, 0),
                child: completed,
              ),
          ],
        ),
      );
    },
  );

  Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );

  Widget _registrationRow(MyTournamentEnrollment e, {bool action = false}) {
    final id = e.registration.registrationId;
    return MyTournamentsRegistrationRow(
      key: ValueKey('my-tournaments-row-$id'),
      enrollment: e,
      openRow: _openRow,
      busy: _cancellingId == id,
      onOpen: () => _resume(e),
      onMore: () => _showActions(e),
      onAction: action ? () => _resume(e) : null,
      onCancel: e.canCancelRegistration
          ? () => _showActions(e, confirmCancel: true)
          : null,
    );
  }

  Widget _ongoingPanel({
    required MyTournamentsPageState? state,
    required bool failed,
    required MyTournamentsAgenda agenda,
    required List<MyTournamentStaffEntry> staff,
  }) {
    if (failed) return _failedNote();
    if (state == null) return const MyTournamentsRowsSkeleton();
    final suggestions = agenda.isEmpty
        ? pickOpenTournamentSuggestions(
            ref.watch(discoveryTournamentsProvider).valueOrNull ?? const [],
          )
        : const [];
    return _column([
      if (agenda.needsYou.isNotEmpty) ...[
        const MyTournamentsSectionTitle('Precisa de você'),
        for (final e in agenda.needsYou) _registrationRow(e, action: true),
      ],
      if (agenda.later.isNotEmpty) ...[
        const MyTournamentsSectionTitle('Mais adiante'),
        for (final e in agenda.later) _registrationRow(e),
      ],
      if (agenda.awaitingClose.isNotEmpty) ...[
        const MyTournamentsSectionTitle('Esperando encerramento'),
        for (final e in agenda.awaitingClose) _registrationRow(e),
      ],
      if (suggestions.isNotEmpty) ...[
        const MyTournamentsSectionTitle('Inscrições abertas'),
        for (final t in suggestions)
          MyTournamentsSuggestionRow(
            tournament: t,
            onOpen: () => _openTournament(t.id),
          ),
      ],
      if (agenda.onlyNext)
        MyTournamentsNote(
          title: 'Só este torneio na agenda',
          actionLabel: 'Explorar torneios',
          onAction: _explore,
        ),
      if (staff.isNotEmpty) ...[
        const SizedBox(height: 14),
        MyTournamentsStaffRow(
          subtitle: staff.length == 1
              ? [
                  staff.single.tournamentName,
                  staff.single.role.label,
                ].where((t) => t.isNotEmpty).join(', ')
              : '${staff.length} torneios',
          onTap: () => _openStaff(staff),
        ),
      ],
    ]);
  }

  Widget _historyRow(
    MyTournamentEnrollment e, {
    required List<MyTournamentEnrollment> completed,
    required List<AthletePodium> podiums,
  }) => MyTournamentsHistoryRow(
    key: ValueKey('my-tournaments-row-${e.registration.registrationId}'),
    enrollment: e,
    place: myTournamentPodiumPlace(e, podiums: podiums, completed: completed),
    onOpen: () => _resume(e),
  );

  Widget _historyPanel({
    required MyTournamentsPageState? state,
    required bool failed,
    required List<MyTournamentEnrollment> completed,
    required List<AthletePodium> podiums,
  }) {
    if (failed) return _failedNote();
    if (state == null) return const MyTournamentsRowsSkeleton();
    if (completed.isEmpty) {
      return const MyTournamentsNote(
        title: 'Nenhum torneio encerrado',
        body: 'Quando um torneio seu terminar, ele aparece aqui.',
      );
    }
    return _column([
      const SizedBox(height: 14),
      for (final e in completed)
        _historyRow(e, completed: completed, podiums: podiums),
    ]);
  }

  Widget _failedNote() => const MyTournamentsNote(
    title: 'Suas inscrições não chegaram',
    body: 'Confira sua conexão e tente de novo.',
  );

  Widget _results(
    MyTournamentsPageState? state,
    List<MyTournamentEnrollment> completed,
    List<AthletePodium> podiums,
  ) {
    if (state == null) return const MyTournamentsRowsSkeleton();
    final found = splitMyTournamentEnrollments(
      filterEnrollmentsByQuery(state.enrollments, _query),
    );
    if (found.ongoing.isEmpty && found.completed.isEmpty) {
      final query = _query.trim();
      return MyTournamentsNote(
        title: query.isEmpty
            ? 'Você ainda não tem torneios'
            : 'Nada com “$query”',
        body: query.isEmpty
            ? null
            : 'Talvez ele ainda esteja aberto para inscrição.',
        actionLabel: 'Explorar torneios',
        onAction: _explore,
      );
    }
    return _column([
      if (found.ongoing.isNotEmpty) ...[
        const MyTournamentsSectionTitle('Em andamento'),
        for (final e in sortOngoingEnrollments(found.ongoing))
          _registrationRow(
            e,
            action: myTournamentNeedOf(e.registration) != MyTournamentNeed.none,
          ),
      ],
      if (found.completed.isNotEmpty) ...[
        const MyTournamentsSectionTitle('Histórico'),
        for (final e in sortCompletedEnrollments(found.completed))
          _historyRow(e, completed: completed, podiums: podiums),
      ],
    ]);
  }
}
