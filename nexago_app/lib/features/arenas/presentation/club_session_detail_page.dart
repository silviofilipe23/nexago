import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../data/arena_clubs_repository.dart';
import '../domain/arena_club_providers.dart';
import '../domain/arena_club_session.dart';
import '../domain/arenas_providers.dart';
import 'widgets/club_session/club_session_body.dart';
import 'widgets/club_session/club_session_leave_sheet.dart';

/// Sessão do Clubinho (atleta): o tabuleiro de vagas ao vivo + entrar/sair com
/// PIX.
class ClubSessionDetailPage extends ConsumerStatefulWidget {
  const ClubSessionDetailPage({
    super.key,
    required this.sessionId,
    this.clock = DateTime.now,
  });

  final String sessionId;

  /// Fonte do "agora", injetável para teste.
  final DateTime Function() clock;

  @override
  ConsumerState<ClubSessionDetailPage> createState() =>
      _ClubSessionDetailPageState();
}

class _ClubSessionDetailPageState extends ConsumerState<ClubSessionDetailPage> {
  bool _isLeaving = false;

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(clubSessionProvider(widget.sessionId));

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: sessionAsync.when(
        data: (session) {
          if (session == null) {
            return SafeArea(
              child: AppEmptyView(
                icon: Icons.groups_outlined,
                title: 'Sessão não encontrada',
                subtitle: 'Este clubinho pode ter sido removido.',
                actionLabel: 'Voltar',
                onAction: _back,
              ),
            );
          }
          return _buildSession(session);
        },
        loading: () => const SafeArea(
          child: AppLoadingView(message: 'Carregando clubinho...'),
        ),
        error: (e, _) => SafeArea(
          child: AppErrorView(
            title: 'Não foi possível carregar',
            message: e.toString().replaceFirst('Exception: ', ''),
            onRetry: () =>
                ref.invalidate(clubSessionProvider(widget.sessionId)),
          ),
        ),
      ),
    );
  }

  Widget _buildSession(ArenaClubSession session) {
    final meAsync = ref.watch(myClubParticipantProvider(widget.sessionId));
    final listAsync =
        ref.watch(clubSessionParticipantsProvider(widget.sessionId));
    final arenasAsync = ref.watch(partnerArenasStreamProvider);
    final me = meAsync.valueOrNull;

    return ClubSessionBody(
      session: session,
      participants: listAsync.valueOrNull,
      me: me,
      myId: me?.athleteId ?? ref.watch(authProvider).valueOrNull?.uid,
      isReady: _hasSettled(listAsync) && _hasSettled(meAsync),
      isCoverLoading: arenasAsync.isLoading && !arenasAsync.hasValue,
      coverUrl: arenasAsync.valueOrNull
          ?.where((a) => a.id == session.arenaId)
          .firstOrNull
          ?.coverUrl,
      isLeaving: _isLeaving,
      clock: widget.clock,
      onBack: _back,
      onJoin: _goToPix,
      onLeave: () => _confirmLeave(session),
    );
  }

  /// Já respondeu, com dado ou com erro. No erro a tela segue com o que tem:
  /// entrar na lista não depende dos nomes.
  static bool _hasSettled(AsyncValue<Object?> value) =>
      value.hasValue || value.hasError;

  /// Aberta pelo toque no push, a sessão é a única tela da pilha: sem o
  /// fallback o voltar não tinha para onde ir.
  void _back() => popOrGo(context, AppRoutes.home);

  void _goToPix() {
    final uid = ref.read(authProvider).valueOrNull?.uid;
    if (uid == null || uid.isEmpty) {
      showAppSnackBar(
        context,
        'Faça login para entrar na lista.',
        isError: true,
      );
      return;
    }
    context.pushNamed(
      AppRouteNames.clubSessionPix,
      pathParameters: {'sessionId': widget.sessionId},
    );
  }

  Future<void> _confirmLeave(ArenaClubSession session) async {
    if (_isLeaving) return;
    final confirmed = await showClubSessionLeaveSheet(
      context,
      session: session,
      me: ref.read(myClubParticipantProvider(widget.sessionId)).valueOrNull,
      clock: widget.clock,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isLeaving = true);
    try {
      final result = await ref
          .read(arenaClubsRepositoryProvider)
          .leaveSession(sessionId: widget.sessionId);
      if (!mounted) return;
      showAppSnackBar(
        context,
        result.refunded
            ? 'Você saiu da lista. O estorno do PIX foi solicitado.'
            : 'Você saiu da lista.',
      );
    } on ArenaClubException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isLeaving = false);
    }
  }
}
