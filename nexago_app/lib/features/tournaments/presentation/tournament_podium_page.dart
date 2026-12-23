import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_status_views.dart';
import '../domain/podium/tournament_podium_view.dart';
import '../domain/podium/tournament_podium_view_providers.dart';
import '../domain/tournament_discovery_providers.dart';
import 'focus/campaign_story_page.dart';
import 'widgets/tournament_detail/tournament_detail_subpage_scaffold.dart';
import 'widgets/tournament_podium/podium_skeleton.dart';
import 'widgets/tournament_podium/tournament_podium_body.dart';
import 'widgets/tournament_poster/tournament_poster_navigation.dart';

/// Pódio do torneio (visual Degraus): uma categoria por vez, com a campanha de
/// quem subiu e a do atleta logado.
class TournamentPodiumPage extends ConsumerStatefulWidget {
  const TournamentPodiumPage({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  ConsumerState<TournamentPodiumPage> createState() =>
      _TournamentPodiumPageState();
}

class _TournamentPodiumPageState extends ConsumerState<TournamentPodiumPage> {
  /// Último pódio pronto. Uma recarga ou um erro de passagem não pode desmontar
  /// a tela: quem está lendo perderia a categoria, o degrau e a rolagem.
  PodiumScreenView? _lastReady;

  String get _tournamentId => widget.tournamentId;

  @override
  void didUpdateWidget(TournamentPodiumPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tournamentId != widget.tournamentId) _lastReady = null;
  }

  @override
  Widget build(BuildContext context) {
    final viewAsync = ref.watch(tournamentPodiumViewProvider(_tournamentId));
    void back() => tournamentDetailSubpageBack(context);

    final current = viewAsync.valueOrNull;
    if (viewAsync is AsyncData || current != null) _lastReady = current;
    final ready = _lastReady;
    if (ready != null && ready.categories.isNotEmpty) {
      return _body(context, ready, back);
    }

    return viewAsync.when(
      loading: () => Scaffold(
        backgroundColor: context.themeColors.canvas,
        body: PodiumSkeleton(onBack: back),
      ),
      error: (error, _) => _PodiumMessage(
        child: AppErrorView(
          title: 'Algo deu errado',
          message: friendlyErrorMessage(
            error,
            action: 'Não foi possível carregar o pódio',
            logReason: 'torneio:podio',
          ),
          retryLabel: 'Tentar de novo',
          onRetry: _retry,
        ),
      ),
      data: (view) {
        if (view == null) {
          return _PodiumMessage(
            child: AppEmptyView(
              icon: Icons.emoji_events_outlined,
              title: 'Torneio não encontrado',
              subtitle:
                  'O torneio pode ter sido removido ou o link está '
                  'desatualizado.',
              actionLabel: 'Voltar',
              onAction: back,
            ),
          );
        }
        return const _PodiumMessage(
          child: AppEmptyView(
            icon: Icons.emoji_events_outlined,
            title: 'Nenhum pódio por aqui',
            subtitle: 'Este torneio ainda não tem categorias.',
          ),
        );
      },
    );
  }

  /// O provider só lê estes dois: são eles que falham e recomeçam.
  void _retry() {
    ref.invalidate(tournamentDetailProvider(_tournamentId));
    ref.invalidate(tournamentMatchCardsProvider(_tournamentId));
  }

  Widget _body(BuildContext context, PodiumScreenView view, VoidCallback back) {
    final navigation = TournamentPosterNavigation(context, _tournamentId);
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: TournamentPodiumBody(
        key: ValueKey(_tournamentId),
        view: view,
        onBack: back,
        onOpenMatch: navigation.openMatch,
        onOpenTeam: (teamId) => context.pushNamed(
          AppRouteNames.teamProfile,
          pathParameters: {'teamId': teamId},
        ),
        onOpenAward: (categoryId) => context.pushNamed(
          AppRouteNames.tournamentVoting,
          pathParameters: {
            'tournamentId': _tournamentId,
            'categoryId': categoryId,
          },
        ),
        onOpenBracket: navigation.openCategory,
        onShareCampaign: (story) => openCampaignStory(context, story),
      ),
    );
  }
}

/// Estados sem pódio, com o cabeçalho das subpáginas do torneio.
class _PodiumMessage extends StatelessWidget {
  const _PodiumMessage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      TournamentDetailSubpageScaffold(title: 'Pódio', body: child);
}
