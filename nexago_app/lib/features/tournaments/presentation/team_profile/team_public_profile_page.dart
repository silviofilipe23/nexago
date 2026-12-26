import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../athlete/domain/athlete_public_profile_providers.dart';
import '../../domain/team_follow_providers.dart';
import '../../domain/team_profile/team_profile_insights.dart';
import '../../domain/team_profile/team_public_profile_models.dart';
import '../../domain/team_profile/team_public_profile_providers.dart';
import '../../domain/team_profile/team_share_card.dart';
import 'share/team_share_card_page.dart';
import 'widgets/team_profile_body.dart';
import 'widgets/team_profile_palette.dart';

class TeamPublicProfilePage extends ConsumerStatefulWidget {
  const TeamPublicProfilePage({super.key, required this.teamId});

  final String teamId;

  @override
  ConsumerState<TeamPublicProfilePage> createState() =>
      _TeamPublicProfilePageState();
}

class _TeamPublicProfilePageState extends ConsumerState<TeamPublicProfilePage> {
  Future<void> _refresh() async {
    ref.invalidate(teamPublicProfileProvider(widget.teamId));
    ref.invalidate(teamMatchHistoryProvider(widget.teamId));
    ref.invalidate(teamIsFollowedProvider(widget.teamId));
    await Future.wait([
      ref.read(teamPublicProfileProvider(widget.teamId).future),
      ref.read(teamMatchHistoryProvider(widget.teamId).future),
    ]);
  }

  /// O card precisa do histórico (aproveitamento, títulos, últimas etapas):
  /// espera o que ainda estiver carregando — falha nele sai com zeros.
  Future<void> _share(TeamPublicProfile profile) async {
    var history = const TeamMatchHistoryBundle();
    try {
      history = await ref.read(teamMatchHistoryProvider(widget.teamId).future);
    } catch (_) {}
    if (!mounted) return;
    final data = teamShareCardDataFromHistory(
      profile: profile,
      history: history,
      memberDetails: _memberRankDetails(profile),
    );
    await openTeamShareCard(context, data: data);
  }

  /// O ranking individual de cada atleta, para a ficha da dupla. Lê o que a
  /// seção de atletas já carregou: quem ainda não veio fica sem a linha.
  Map<String, String> _memberRankDetails(TeamPublicProfile profile) => {
        for (final member in profile.members)
          if (ref.read(athletePublicRankingProvider(member.uid)).valueOrNull
              case final ranking?)
            member.uid: teamShareMemberRankDetail(ranking),
      };

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(teamPublicProfileProvider(widget.teamId));
    final historyAsync = ref.watch(teamMatchHistoryProvider(widget.teamId));
    final isFollowingAsync = ref.watch(teamIsFollowedProvider(widget.teamId));

    return Scaffold(
      // No tablet, a capa escura continua nas margens da coluna: a hora do
      // sistema, em branco, fica legível também no tema claro.
      backgroundColor: profileAsync.valueOrNull == null
          ? context.themeColors.canvas
          : TeamProfileStageColors.ground,
      body: NexaReadableInset(
        builder: (_, inset) => Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: profileAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: AppColors.brand),
            ),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Não foi possível carregar a equipe.\n$e',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.themeColors.live),
                ),
              ),
            ),
            data: (profile) {
              if (profile == null) {
                return Center(
                  child: Text(
                    'Equipe não encontrada.',
                    style: TextStyle(color: context.themeColors.onSurfaceMuted),
                  ),
                );
              }

              return TeamProfileBody(
                key: ValueKey(widget.teamId),
                profile: profile,
                history: _historyView(profile, historyAsync),
                isFollowing: isFollowingAsync.valueOrNull ?? false,
                onFollowStateChanged: () =>
                    ref.invalidate(teamIsFollowedProvider(widget.teamId)),
                onBack: () => context.pop(),
                onShare:
                    profile.isLookingForPartner ? null : () => _share(profile),
                onRefresh: _refresh,
              );
            },
          ),
        ),
      ),
    );
  }

  /// Um erro numa atualização não apaga o histórico que já estava na tela.
  TeamProfileHistoryView _historyView(
    TeamPublicProfile profile,
    AsyncValue<TeamMatchHistoryBundle> historyAsync,
  ) {
    final points = profile.ranking.points;
    final history = historyAsync.valueOrNull;
    if (history == null) {
      return TeamProfileHistoryView.pending(
        rankingPoints: points,
        failed: historyAsync.hasError && !historyAsync.isLoading,
      );
    }
    return TeamProfileHistoryView.from(
      history: history,
      teamId: widget.teamId,
      rankingPoints: points,
    );
  }
}
