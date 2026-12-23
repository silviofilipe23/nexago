import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/system_ui_overlay_style.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_share.dart';
import '../data/tournament_inscriptions_repository.dart';
import '../domain/enrolled_album/enrolled_album_providers.dart';
import '../domain/enrolled_album/enrolled_album_view.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_enrolled_athletes_providers.dart';
import 'widgets/tournament_detail/tournament_detail_subpage_scaffold.dart';
import 'widgets/tournament_enrolled/album_messages.dart';
import 'widgets/tournament_enrolled/album_skeleton.dart';
import 'widgets/tournament_enrolled/album_top_bar.dart';
import 'widgets/tournament_enrolled/tournament_enrolled_album_body.dart';
import 'widgets/tournament_poster/tournament_poster_navigation.dart';
import 'widgets/tournament_poster/tournament_registration_gate.dart';

/// "Equipes inscritas" (visual Álbum): quem está em cada categoria do torneio
/// e as vagas que sobram.
class TournamentEnrolledAlbumPage extends ConsumerStatefulWidget {
  const TournamentEnrolledAlbumPage({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  ConsumerState<TournamentEnrolledAlbumPage> createState() =>
      _TournamentEnrolledAlbumPageState();
}

class _TournamentEnrolledAlbumPageState
    extends ConsumerState<TournamentEnrolledAlbumPage> {
  /// Última tela pronta. Uma recarga ou um erro de passagem não pode desmontar
  /// a página: quem está lendo perderia a categoria, o bloco e a rolagem.
  EnrolledAlbumView? _lastReady;

  Timer? _refreshTimer;

  /// Instante já tratado: agendado, ou que já disparou. Se a leitura nova
  /// trouxer o mesmo, não há o que rearmar.
  DateTime? _refreshAt;

  String get _tournamentId => widget.tournamentId;

  void _back() => tournamentDetailSubpageBack(context);

  @override
  void didUpdateWidget(TournamentEnrolledAlbumPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tournamentId != widget.tournamentId) _lastReady = null;
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  /// O que a tela oferece depende da hora (inscrição abre, prazo vence). O
  /// `RebuildAt` não serve aqui: só redesenha, e quem decide é o provider.
  void _scheduleRefresh(DateTime? instant) {
    if (instant == _refreshAt) return;
    _refreshAt = instant;
    _refreshTimer?.cancel();
    if (instant != null) _armRefresh(instant);
  }

  void _armRefresh(DateTime instant) {
    final remaining = _remainingUntil(instant);
    if (remaining <= Duration.zero) return;
    _refreshTimer = Timer(remaining, () => _refreshIfReached(instant));
  }

  /// O timer conta tempo decorrido, não hora de parede: se o relógio do
  /// aparelho mudou no caminho, ainda pode faltar.
  void _refreshIfReached(DateTime instant) {
    if (_remainingUntil(instant) > Duration.zero) {
      _armRefresh(instant);
      return;
    }
    ref.invalidate(tournamentEnrolledAlbumViewProvider(_tournamentId));
  }

  Duration _remainingUntil(DateTime instant) =>
      instant.difference(ref.read(enrolledAlbumClockProvider)());

  @override
  Widget build(BuildContext context) {
    final viewAsync = ref.watch(
      tournamentEnrolledAlbumViewProvider(_tournamentId),
    );
    final current = viewAsync.valueOrNull;
    if (viewAsync is AsyncData || current != null) _lastReady = current;
    final ready = _lastReady;
    _scheduleRefresh(ready?.refreshAt);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(
        context.themeColors.isDark ? Brightness.dark : Brightness.light,
      ),
      child: ready == null ? _pending(viewAsync) : _ready(ready),
    );
  }

  Widget _pending(AsyncValue<EnrolledAlbumView?> viewAsync) => viewAsync.when(
    loading: () => Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: AlbumSkeleton(onBack: _back),
    ),
    error: (error, _) => _message(
      AppErrorView(
        title: 'Algo deu errado',
        message: friendlyErrorMessage(
          error,
          action: 'Não foi possível carregar as equipes inscritas',
          logReason: 'torneio:equipes-inscritas',
        ),
        retryLabel: 'Tentar de novo',
        onRetry: _retry,
      ),
    ),
    data: (_) => _message(
      AppEmptyView(
        icon: Icons.emoji_events_outlined,
        title: 'Torneio não encontrado',
        subtitle:
            'O torneio pode ter sido removido ou o link está desatualizado.',
        actionLabel: 'Voltar',
        onAction: _back,
      ),
    ),
  );

  Widget _ready(EnrolledAlbumView view) {
    // Esconder a entrada no detalhe não fecha a rota: sem isto o link direto
    // mostraria a lista que o organizador escolheu não expor.
    if (view.isRosterHidden) {
      return _message(
        const AlbumRosterHiddenMessage(),
        deadlineLine: view.deadlineLine,
      );
    }
    if (view.categories.isEmpty) {
      return _message(
        const AlbumNoCategoriesMessage(),
        deadlineLine: view.deadlineLine,
      );
    }
    return TournamentEnrolledAlbumBody(
      key: ValueKey(_tournamentId),
      view: view,
      onBack: _back,
      onOpenPerson: _openPerson,
      onOpenTeam: _openTeam,
      onAction: _runAction,
      onInvite: (message) => unawaited(nexaShareText(context, message)),
    );
  }

  Widget _message(Widget child, {String? deadlineLine}) => _AlbumMessagePage(
    onBack: _back,
    deadlineLine: deadlineLine,
    child: child,
  );

  /// As fontes que a tela espera: são elas que falham e recomeçam.
  void _retry() {
    ref.invalidate(tournamentDetailProvider(_tournamentId));
    ref.invalidate(tournamentEnrolledTeamsProvider(_tournamentId));
    ref.invalidate(tournamentCategoryEnrollmentCountsProvider(_tournamentId));
  }

  void _openPerson(String uid) => context.pushNamed(
    AppRouteNames.athleteProfile,
    queryParameters: {'userId': uid},
  );

  void _openTeam(String teamId) => context.pushNamed(
    AppRouteNames.teamProfile,
    pathParameters: {'teamId': teamId},
  );

  void _runAction(EnrolledAlbumAction action) {
    switch (action.kind) {
      case EnrolledAlbumActionKind.myRegistration:
        TournamentPosterNavigation(context, _tournamentId).openMyRegistration();
      case EnrolledAlbumActionKind.register:
      case EnrolledAlbumActionKind.waitlist:
      case EnrolledAlbumActionKind.continueRegistration:
        openTournamentRegistration(
          context,
          ref,
          tournamentId: _tournamentId,
          categoryId: action.categoryId,
        );
    }
  }
}

/// Estados sem grade, com a mesma barra do topo.
class _AlbumMessagePage extends StatelessWidget {
  const _AlbumMessagePage({
    required this.onBack,
    required this.child,
    this.deadlineLine,
  });

  final VoidCallback onBack;
  final String? deadlineLine;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.themeColors.canvas,
    body: Column(
      children: [
        AlbumTopBar(onBack: onBack, deadlineLine: deadlineLine),
        Expanded(child: child),
      ],
    ),
  );
}
