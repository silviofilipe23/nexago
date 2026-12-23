import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../../core/ui/nexa_share.dart';
import '../../../core/ui/rebuild_at.dart';
import '../../athlete/domain/athlete_profile_providers.dart';
import '../../athlete/domain/daily_mission_sync_provider.dart';
import '../../athlete/domain/tournament_access_providers.dart';
import '../../organizer/domain/tournament_reviews/organizer_tournament_review_providers.dart';
import '../../organizer_public_profile/domain/organizer_public_profile_logic.dart';
import '../../organizer_public_profile/domain/organizer_public_profile_providers.dart';
import '../data/tournament_inscriptions_repository.dart';
import '../data/tournament_spot_pass_repository.dart';
import '../domain/tournament_detail_model.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_enrolled_athletes_providers.dart';
import '../domain/tournament_poster_logic.dart';
import '../domain/tournament_poster_models.dart';
import '../domain/tournament_review_logic.dart';
import '../domain/tournament_review_providers.dart';
import '../domain/tournament_review_public_logic.dart';
import 'widgets/tournament_poster/poster_action_bar.dart';
import 'widgets/tournament_poster/poster_categories_sheet.dart';
import 'widgets/tournament_poster/poster_category_sheet.dart';
import 'widgets/tournament_poster/poster_skeleton.dart';
import 'widgets/tournament_poster/poster_top_bar.dart';
import 'widgets/tournament_poster/tournament_poster_body.dart';
import 'widgets/tournament_poster/tournament_poster_navigation.dart';

/// De quanto em quanto tempo a contagem ("em 30 min") anda no dia do evento.
const Duration _eventTick = Duration(seconds: 30);

void _handleBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  context.go(AppRoutes.tournamentDiscoveryList);
}

/// Detalhe do torneio (visual Pôster): antes, durante e depois do evento.
class TournamentDetailPage extends ConsumerWidget {
  const TournamentDetailPage({
    super.key,
    required this.tournamentId,
    this.clock = DateTime.now,
  });

  final String tournamentId;

  /// Fonte do "agora", injetável para teste.
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: NexaAsyncView<TournamentDetail?>(
        value: ref.watch(tournamentDetailProvider(tournamentId)),
        onRetry: () => ref.invalidate(tournamentDetailProvider(tournamentId)),
        errorTitle: 'Não foi possível carregar',
        errorMessage: 'Não foi possível carregar o torneio.',
        skeleton: const PosterSkeleton(),
        emptyWhen: (tournament) => tournament == null,
        empty: AppEmptyView(
          icon: Icons.emoji_events_outlined,
          title: 'Torneio não encontrado',
          subtitle:
              'O torneio pode ter sido removido ou o link está desatualizado.',
          actionLabel: 'Voltar',
          onAction: () => _handleBack(context),
        ),
        // Abertura agendada: quem está parado aqui esperando as 10:00 vê a
        // barra de inscrição aparecer. Os `watch` ficam no build do próprio
        // conteúdo, nunca neste builder.
        data: (tournament) => RebuildAt(
          instant: tournament!.registrationOpensAt,
          clock: clock,
          builder: (_, _) => _TournamentPosterContent(
            key: ValueKey(tournament.id),
            tournament: tournament,
            clock: clock,
          ),
        ),
      ),
    );
  }
}

class _TournamentPosterContent extends ConsumerStatefulWidget {
  const _TournamentPosterContent({
    super.key,
    required this.tournament,
    required this.clock,
  });

  final TournamentDetail tournament;
  final DateTime Function() clock;

  @override
  ConsumerState<_TournamentPosterContent> createState() =>
      _TournamentPosterContentState();
}

class _TournamentPosterContentState
    extends ConsumerState<_TournamentPosterContent> {
  String? _selectedCategoryId;
  Timer? _ticker;

  String get _id => widget.tournament.id;

  TournamentPosterNavigation get _navigation =>
      TournamentPosterNavigation(context, _id);

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _awardExploreMission();
    final review = _watchReview();
    final input = _watchInput(review);
    final view = buildTournamentPosterView(input);
    final isEventOn = _isEventOn(view.moment);
    _syncTicker(isEventOn: isEventOn);

    return Stack(
      fit: StackFit.expand,
      children: [
        PosterTopBarHost(
          header: view.header,
          coverHeight: TournamentPosterBody.coverHeightFor(context, view),
          titleAlwaysVisible: isEventOn,
          onBack: () => _handleBack(context),
          onShare: _share,
          child: TournamentPosterBody(
            view: view,
            tournament: widget.tournament,
            organizer: _watchOrganizer(),
            navigation: _navigation,
            teams: _watchTeams(view.moment),
            hasRegistration:
                view.myStatus != null || input.teamIdsByCategoryId.isNotEmpty,
            reviewState: review.state,
            reviewClosesLabel: review.closesLabel,
            onToggleCategory: _toggleCategory,
            onCategoryDetails: (category) =>
                unawaited(_openCategoryDetails(category)),
            onOpenCategories: () => unawaited(_openAllCategories(view)),
          ),
        ),
        // Fora da rolagem: responde mesmo com a lista deslizando.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: PosterActionBar(
            action: view.action,
            onPressed: () => _runAction(view),
          ),
        ),
      ],
    );
  }

  // ── Leitura (chamado só dentro do build) ──────────────────────────────────

  TournamentPosterInput _watchInput(_ReviewInvite review) {
    final auth = ref.watch(authProvider);
    final registrations = ref.watch(
      tournamentUserRegistrationsByCategoryProvider(_id),
    );
    final waitlist = ref.watch(tournamentUserWaitlistByCategoryProvider(_id));
    final counts = ref.watch(tournamentCategoryEnrollmentCountsProvider(_id));
    final profile = ref.watch(athleteProfileProvider);
    return TournamentPosterInput(
      tournament: widget.tournament,
      now: widget.clock(),
      enrollmentByCategoryId: counts.valueOrNull ?? const {},
      enrollmentCountsResolved: counts.hasValue,
      registrationsByCategoryId: registrations.valueOrNull ?? const {},
      waitlistByCategoryId: waitlist.valueOrNull ?? const {},
      registrationResolved:
          auth.hasValue && registrations.hasValue && waitlist.hasValue,
      spotPassCategoryIds:
          ref.watch(tournamentSpotPassCategoryIdsProvider(_id)).valueOrNull ??
          const {},
      teamIdsByCategoryId:
          ref.watch(tournamentUserTeamIdsByCategoryProvider(_id)).valueOrNull ??
          const {},
      cards:
          ref.watch(tournamentMatchCardsProvider(_id)).valueOrNull ?? const [],
      profile: profile.valueOrNull,
      profileResolved: profile.hasValue,
      selectedCategoryId: _selectedCategoryId,
      reviewState: review.state,
      reviewClosesLabel: review.closesLabel,
      reviewBadge: tournamentReviewBadgeLabel(
        ref.watch(tournamentReviewSummaryProvider(_id)).valueOrNull,
      ),
    );
  }

  _ReviewInvite _watchReview() {
    final invite = ref.watch(tournamentReviewInviteProvider(_id)).valueOrNull;
    return (
      state: tournamentReviewCtaState(invite, widget.clock()),
      closesLabel: invite == null
          ? null
          : tournamentReviewDayMonth(invite.closesAt),
    );
  }

  /// Só com perfil público exibível a linha leva o nome da marca, a logo e o
  /// toque; sem ele, segue o nome da conta.
  PosterOrganizer _watchOrganizer() {
    final managerId = widget.tournament.managerId?.trim() ?? '';
    final accountName = ref.watch(
      tournamentOrganizerDisplayProvider(managerId),
    );
    if (managerId.isEmpty) return PosterOrganizer(name: accountName);
    final profile = ref
        .watch(organizerPublicProfileProvider(managerId))
        .valueOrNull;
    final publicProfile = profile?.isDisplayable == true ? profile : null;
    return PosterOrganizer(
      name: organizerDisplayNameFor(profile, fallback: accountName),
      logoUrl: publicProfile?.logoUrl,
      organizerId: publicProfile?.uid,
      reputation: organizerReputationLabel(
        ref.watch(organizerReputationProvider(managerId)).valueOrNull,
      ),
    );
  }

  /// Leitura cara (inscrições + elencos + perfis) e que a regra do Firestore
  /// só dá a quem está logado: assina apenas quando a faixa vai aparecer.
  PosterTeamsPreview? _watchTeams(TournamentPosterMoment moment) {
    final isSignedIn = ref.watch(authProvider).valueOrNull != null;
    if (moment != TournamentPosterMoment.upcoming ||
        !isSignedIn ||
        !widget.tournament.enrolledTeamsVisible) {
      return null;
    }
    final teams = ref.watch(tournamentEnrolledTeamsProvider(_id)).valueOrNull;
    return teams == null ? null : buildPosterTeamsPreview(teams);
  }

  // ── Efeitos ───────────────────────────────────────────────────────────────

  /// A missão ignora repetição; repete a cada build porque a sessão pode chegar
  /// depois do torneio.
  void _awardExploreMission() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        tryAwardExploreTournamentMission(ref, listingId: 'tournament_$_id'),
      );
    });
  }

  void _syncTicker({required bool isEventOn}) {
    if (!isEventOn) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(_eventTick, (_) => setState(() {}));
  }

  // ── Toques ────────────────────────────────────────────────────────────────

  void _share() => unawaited(
    nexaShareText(
      context,
      'Confira o torneio ${widget.tournament.name} no NexaGO!',
    ),
  );

  void _toggleCategory(PosterCategory category) => setState(() {
    _selectedCategoryId = _selectedCategoryId == category.id
        ? null
        : category.id;
  });

  Future<void> _openCategoryDetails(PosterCategory category) async =>
      _applyChoice(await showPosterCategorySheet(context, category: category));

  /// Durante e depois do evento a folha é por horário; antes, é de escolha.
  Future<void> _openAllCategories(TournamentPosterView view) async {
    final schedule = view.schedule;
    if (schedule == null) return _pickCategory(view);
    _applyChoice(
      await showPosterScheduleSheet(
        context,
        schedule: schedule,
        count: view.categories.length,
        filters: view.categoryFilters,
      ),
    );
  }

  Future<void> _pickCategory(TournamentPosterView view, {String? title}) async {
    final result = await showPosterPickSheet(
      context,
      title: title,
      categories: view.categories,
      athleteKnown: view.athleteKnown,
      filters: view.categoryFilters,
    );
    _applyChoice(result);
  }

  void _applyChoice(PosterCategoryResult? result) {
    if (result == null || !mounted) return;
    switch (result.choice) {
      case PosterCategoryChoice.toggle:
        _toggleCategory(result.category);
      case PosterCategoryChoice.open:
        _navigation.openCategory(result.category.id);
    }
  }

  void _runAction(TournamentPosterView view) {
    final action = view.action;
    switch (action.kind) {
      case PosterActionKind.register when action.categoryId == null:
        _registerInSome(view);
      case PosterActionKind.register:
      case PosterActionKind.waitlist:
      case PosterActionKind.continueRegistration:
        _register(categoryId: action.categoryId);
      case PosterActionKind.focus:
        _navigation.openFocus();
      case PosterActionKind.review:
        _navigation.openReview();
      case PosterActionKind.none:
        break;
    }
  }

  /// Nada marcado: escolhe primeiro. Com uma só em que dá para entrar não há o
  /// que escolher, e sem categoria cadastrada quem resolve é o assistente. Se
  /// essa uma só aceita fila, ele vê isso na folha antes de entrar.
  void _registerInSome(TournamentPosterView view) {
    final open = [
      for (final category in view.categories)
        if (category.selectable) category,
    ];
    if (view.categories.isEmpty) return _register();
    final only = open.length == 1 ? open.single : null;
    if (only?.action == PosterCategoryAction.register) {
      return _register(categoryId: only?.id);
    }
    unawaited(_pickCategory(view, title: 'Em qual categoria?'));
  }

  void _register({String? categoryId}) {
    final access = ref.read(tournamentAccessStateProvider);
    if (access.canAccess) {
      _navigation.openRegistration(categoryId: categoryId);
      return;
    }
    final message = access.snackbarMessage;
    if (message != null) showAppSnackBar(context, message, isError: true);
    if (!access.onboardingCompleted) {
      context.go(AppRoutes.athleteOnboardingWelcome);
    } else {
      context.pushNamed(AppRouteNames.athleteCompleteProfile);
    }
  }
}

typedef _ReviewInvite = ({TournamentReviewCtaState state, String? closesLabel});

/// O evento está acontecendo: nome já na barra e contagem andando.
bool _isEventOn(TournamentPosterMoment moment) =>
    moment == TournamentPosterMoment.gameDay ||
    moment == TournamentPosterMoment.running;
