import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_share.dart';
import '../../athlete/domain/daily_mission_sync_provider.dart';
import '../../athlete/domain/tournament_access_providers.dart';
import '../../ladder/presentation/ladder_page.dart';
import '../domain/league_ranking_providers.dart';
import '../domain/league_season/league_season_providers.dart';
import '../domain/league_season/league_season_view.dart';
import '../domain/tournament_discovery_providers.dart';
import 'widgets/league_season/league_season_body.dart';
import 'widgets/league_season/season_skeleton.dart';
import 'widgets/tournament_detail/tournament_detail_subpage_scaffold.dart';
import 'widgets/tournament_poster/tournament_poster_navigation.dart';

/// Detalhe da liga (visual Temporada): uma página por etapa, a Grande Final no
/// fim e o ranking na folha presa embaixo.
///
/// A página só lê os providers e navega. Liga em escada não passa por aqui: a
/// tela dela é a do ranking em escada.
class LeagueDetailPage extends ConsumerStatefulWidget {
  const LeagueDetailPage({super.key, required this.leagueId});

  final String leagueId;

  @override
  ConsumerState<LeagueDetailPage> createState() => _LeagueDetailPageState();
}

class _LeagueDetailPageState extends ConsumerState<LeagueDetailPage> {
  bool _missionTried = false;

  String get _leagueId => widget.leagueId;

  @override
  void didUpdateWidget(LeagueDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leagueId != widget.leagueId) _missionTried = false;
  }

  @override
  Widget build(BuildContext context) {
    // Liga em escada: a página dela é a do ranking (etapas = rodadas).
    final ladderId = ref
        .watch(leagueDetailProvider(_leagueId))
        .valueOrNull
        ?.ladderId;
    if (ladderId != null) return LadderPage(ladderId: ladderId);

    final viewAsync = ref.watch(leagueSeasonViewProvider(_leagueId));
    void back() => tournamentDetailSubpageBack(context);

    final view = viewAsync.valueOrNull;
    if (view != null) {
      _awardExploreMission();
      return Scaffold(
        backgroundColor: context.themeColors.canvas,
        body: LeagueSeasonBody(
          key: ValueKey(_leagueId),
          view: view,
          callbacks: _callbacks(view, back),
        ),
      );
    }

    return viewAsync.when(
      loading: () => Scaffold(
        backgroundColor: context.themeColors.canvas,
        body: const SeasonSkeleton(),
      ),
      error: (error, _) => _LeagueMessage(
        child: AppErrorView(
          title: 'Algo deu errado',
          message: friendlyErrorMessage(
            error,
            action: 'Não foi possível carregar a liga',
            logReason: 'liga:detalhe',
          ),
          retryLabel: 'Tentar de novo',
          onRetry: _retry,
        ),
      ),
      data: (_) => _LeagueMessage(
        child: AppEmptyView(
          icon: Icons.emoji_events_outlined,
          title: 'Liga não encontrada',
          subtitle:
              'A liga pode ter sido removida ou o link está desatualizado.',
          actionLabel: 'Voltar',
          onAction: back,
        ),
      ),
    );
  }

  /// O provider da tela só não abre sem estes três.
  void _retry() {
    ref.invalidate(leagueDetailProvider(_leagueId));
    ref.invalidate(discoveryTournamentsProvider);
    ref.invalidate(leagueTeamRankingsProvider(_leagueId));
  }

  /// Missão "explorar um torneio": vale uma vez por liga, quando a tela abre.
  void _awardExploreMission() {
    if (_missionTried) return;
    _missionTried = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        tryAwardExploreTournamentMission(ref, listingId: 'league_$_leagueId'),
      );
    });
  }

  LeagueSeasonBodyCallbacks _callbacks(
    LeagueSeasonView view,
    VoidCallback back,
  ) {
    return LeagueSeasonBodyCallbacks(
      onBack: back,
      onShare: () => unawaited(nexaShareText(context, view.shareText)),
      onStageAction: _onStageAction,
      onOpenTournament: _openTournament,
      onOpenPodium: (id) => _tournament(id).openPodium(),
      onOpenTeam: _openTeam,
      onOpenProfile: _openProfile,
      onOpenOrganizer: (id) => _tournament('').openOrganizer(id),
    );
  }

  TournamentPosterNavigation _tournament(String tournamentId) =>
      TournamentPosterNavigation(context, tournamentId);

  void _openTournament(String tournamentId) {
    context.pushNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': tournamentId},
    );
  }

  void _openTeam(String teamId) {
    context.pushNamed(
      AppRouteNames.teamProfile,
      pathParameters: {'teamId': teamId},
    );
  }

  void _openProfile(LeagueSeasonRow row) {
    switch (row.profileKind) {
      case LeagueSeasonProfileKind.team:
        _openTeam(row.id);
      case LeagueSeasonProfileKind.athlete:
        context.pushNamed(
          AppRouteNames.athleteProfile,
          queryParameters: {'userId': row.id},
        );
    }
  }

  void _onStageAction(LeagueStageOpenPage page, LeagueStageAction action) {
    final navigation = _tournament(page.tournamentId);
    switch (action.kind) {
      case LeagueStageActionKind.register:
      case LeagueStageActionKind.waitlist:
      case LeagueStageActionKind.continueRegistration:
        _register(navigation, categoryId: action.categoryId);
      case LeagueStageActionKind.viewRegistration:
        navigation.openMyRegistration();
      case LeagueStageActionKind.openTournament:
        _openTournament(page.tournamentId);
    }
  }

  /// A mesma barreira do detalhe do torneio: sem perfil completo, a inscrição
  /// leva primeiro ao cadastro.
  void _register(TournamentPosterNavigation navigation, {String? categoryId}) {
    final access = ref.read(tournamentAccessStateProvider);
    if (access.canAccess) {
      navigation.openRegistration(categoryId: categoryId);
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

/// Estados sem liga, com o cabeçalho das subpáginas.
class _LeagueMessage extends StatelessWidget {
  const _LeagueMessage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      TournamentDetailSubpageScaffold(title: 'Liga', body: child);
}
