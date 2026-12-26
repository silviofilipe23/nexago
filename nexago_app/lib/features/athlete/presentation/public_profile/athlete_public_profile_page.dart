import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/ui/nexa_share.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../domain/athlete_follow_providers.dart';
import '../../domain/athlete_display_name.dart';
import '../../domain/athlete_profile.dart';
import '../../domain/athlete_profile_providers.dart';
import '../../domain/athlete_public_profile_models.dart';
import '../../domain/athlete_public_profile_providers.dart';
import '../../domain/gamification_providers.dart';
import '../../domain/public_profile_game_summary.dart';
import '../../domain/sand_rank/sand_rank_providers.dart';
import '../../../arenas/domain/booking_result_record.dart';
import '../../../arenas/domain/booking_result_record_providers.dart';
import '../../../arenas/domain/pelada.dart';
import '../../../../core/errors/friendly_error_message.dart';
import 'widgets/public_profile_achievements_tab.dart';
import 'widgets/public_profile_body.dart';
import 'widgets/public_profile_identity.dart';
import 'widgets/public_profile_matches_tab.dart';
import 'widgets/public_profile_overview_tab.dart';
import 'widgets/public_profile_peladas_tab.dart';
import 'widgets/public_profile_professor_widgets.dart';
import 'widgets/public_profile_tab_bar.dart';
import 'widgets/public_profile_tournaments_tab.dart';

class AthletePublicProfilePage extends ConsumerStatefulWidget {
  const AthletePublicProfilePage({
    super.key,
    required this.userId,
    this.professorView = false,
    this.onProfessorEvaluate,
  });

  final String userId;

  /// Aberto pelo professor a partir do aluno (I1–I6). Mostra a faixa "visto
  /// como professor", a aba Torneios e a nota com os números do aluno; troca
  /// as ações sociais (seguir, convidar) por nada. NÃO libera dado nenhum:
  /// a privacidade é a mesma de qualquer visitante (ver
  /// [publicProfileVisibilityFor]).
  final bool professorView;

  /// Ação "Avaliar aluno" da nota do professor.
  final VoidCallback? onProfessorEvaluate;

  @override
  ConsumerState<AthletePublicProfilePage> createState() =>
      _AthletePublicProfilePageState();
}

class _AthletePublicProfilePageState
    extends ConsumerState<AthletePublicProfilePage> {
  var _followLoading = false;

  Future<void> _toggleFollow() async {
    final user = ref.read(authProvider).valueOrNull;
    final uid = user?.uid.trim();
    if (uid == null || uid.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Faça login para seguir atletas.')),
      );
      return;
    }

    final isFollowing =
        ref.read(athleteIsFollowingProvider(widget.userId)).valueOrNull ??
            false;

    setState(() => _followLoading = true);
    try {
      await ref.read(athleteFollowServiceProvider).setFollowing(
            followerId: uid,
            athleteId: widget.userId,
            follow: !isFollowing,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
            friendlyErrorMessage(
              e,
              action: 'Não foi possível seguir agora',
              logReason: 'perfil_publico:seguir',
            ),
          )),
        );
      }
    } finally {
      if (mounted) setState(() => _followLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(athleteProfileByIdProvider(widget.userId));
    // Aba Peladas só com pelada confirmada no ano (spec 00d).
    final peladas =
        ref.watch(userConfirmedPeladasProvider(widget.userId)).valueOrNull ??
            const <SavedBookingResult>[];
    final showPeladas = peladasSummary(
          peladasOf(peladas, widget.userId),
          widget.userId,
          year: DateTime.now().year,
        ).sessions >
        0;
    final rankingAsync = ref.watch(athletePublicRankingProvider(widget.userId));
    final partnersAsync = ref.watch(
      athletePublicPartnersProvider(widget.userId),
    );
    final followersAsync = ref.watch(
      athleteFollowersCountProvider(widget.userId),
    );
    final followingAsync = ref.watch(
      athleteFollowingCountProvider(widget.userId),
    );
    final isFollowingAsync = ref.watch(
      athleteIsFollowingProvider(widget.userId),
    );
    final currentUid = ref.watch(authProvider).valueOrNull?.uid.trim();
    final isSelf = currentUid == widget.userId;

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: profileAsync.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: AppColors.brand)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Não foi possível carregar o perfil.\n$e',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.themeColors.live),
            ),
          ),
        ),
        data: (profile) {
          if (profile == null) {
            return Center(
              child: Text(
                'Perfil não encontrado.',
                style: TextStyle(color: context.themeColors.onSurfaceMuted),
              ),
            );
          }

          final visibility = publicProfileVisibilityFor(
            profile.privacyPreferences,
            isSelf: isSelf,
            professorView: widget.professorView,
          );
          if (visibility.blocked) {
            if (widget.professorView) {
              return PublicProfileRestrictedView(
                profile: profile,
                onBack: () => context.pop(),
              );
            }
            return _PrivateBlocked(onBack: () => context.pop());
          }

          final ranking = rankingAsync.maybeWhen(
            data: (value) => value,
            orElse: () => const AthletePublicRankingSnapshot(),
          );
          final sportsBase = ref.watch(
            athletePublicSportEntriesProvider(profile),
          );
          // A posição por modalidade chega depois (outra consulta). Enquanto
          // não chega, as entradas seguem sem posição e o card mostra
          // travessão — a seção não espera por ela para aparecer.
          final sports = withSportRanks(
            sportsBase,
            ref.watch(athleteSportRanksProvider(widget.userId)).valueOrNull ??
                const {},
          );
          final partners = visibility.showPartners
              ? partnersAsync.maybeWhen(
                  data: (value) => value,
                  orElse: () => const <AthletePublicPartnerEntry>[],
                )
              : const <AthletePublicPartnerEntry>[];
          final followers = followersAsync.maybeWhen(
            data: (value) => value,
            orElse: () => 0,
          );
          final following = followingAsync.maybeWhen(
            data: (value) => value,
            orElse: () => 0,
          );
          final isFollowing = isFollowingAsync.maybeWhen(
            data: (value) => value,
            orElse: () => false,
          );
          final sandRankEnabled =
              ref.watch(sandRankEnabledProvider).valueOrNull ?? false;
          final sandRankInfo = sandRankEnabled
              ? ref
                  .watch(publicSandRankByUserIdProvider(widget.userId))
                  .valueOrNull
              : null;

          final tabs = PublicProfileTab.visible(
            showPeladas: showPeladas,
            showTournaments: widget.professorView,
          );
          final viewer = widget.professorView
              ? PublicProfileViewer.professor
              : isSelf
                  ? PublicProfileViewer.owner
                  : PublicProfileViewer.visitor;
          final identity = PublicProfileIdentity(
            profile: profile,
            ranking: ranking,
            followers: followers,
            following: following,
            partners: partners,
            sandRank: sandRankInfo?.rank,
            sandRankFrameId: sandRankInfo?.cosmetics.frameId,
          );

          return PublicProfileBody(
            identity: identity,
            viewer: viewer,
            tabs: tabs,
            isFollowing: isFollowing,
            isFollowLoading: _followLoading,
            onFollow: _toggleFollow,
            onEdit: () => context.pushNamed(AppRouteNames.athleteProfileEdit),
            onShare: () => _share(profile),
            onBack: () => context.pop(),
            onRefresh: _refresh,
            tabBuilder: (tab) => switch (tab) {
              PublicProfileTab.overview => PublicProfileOverviewTab(
                  userId: widget.userId,
                  ranking: ranking,
                  sports: sports,
                  highlightPhotoUrls: profile.highlightPhotoUrls,
                  bio: profile.bio ?? '',
                  partners: partners,
                  arePartnersHidden:
                      widget.professorView && !visibility.showPartners,
                  professorSummary: widget.professorView
                      ? PublicProfileProfessorSummary(
                          userId: widget.userId,
                          ranking: ranking,
                          onEvaluate: widget.onProfessorEvaluate,
                        )
                      : null,
                  onPartnerTap: (uid) => context.pushNamed(
                    AppRouteNames.athleteProfile,
                    queryParameters: {'userId': uid},
                  ),
                ),
              PublicProfileTab.matches => PublicProfileMatchesTab(
                  userId: widget.userId,
                  athleteName: athleteDisplayName(profile),
                  onMatchTap: isSelf ? _openMatch : null,
                ),
              PublicProfileTab.tournaments =>
                PublicProfileTournamentsTab(userId: widget.userId),
              PublicProfileTab.peladas => PublicProfilePeladasTab(
                  userId: widget.userId,
                  peladas: peladas,
                ),
              PublicProfileTab.achievements =>
                PublicProfileAchievementsTab(userId: widget.userId),
            },
          );
        },
      ),
    );
  }

  void _openMatch(String matchId) => context.pushNamed(
        AppRouteNames.athleteMatchDetail,
        pathParameters: {'matchId': matchId},
      );

  void _share(AthleteProfile profile) {
    final nome = athleteDisplayName(profile);
    final url = athletePublicProfileUrl(profile);
    // Segue por `nexaShareText`, e não por `nexaShareUri`, porque é ele quem
    // acrescenta a hashtag da campanha.
    nexaShareText(context, 'Confira o perfil de $nome no NexaGO. $url');
  }

  Future<void> _refresh() async {
    ref.invalidate(athleteProfileByIdProvider(widget.userId));
    ref.invalidate(gamificationSummaryByUserIdProvider(widget.userId));
    ref.invalidate(athletePublicRankingProvider(widget.userId));
    ref.invalidate(athletePublicPartnersProvider(widget.userId));
    ref.invalidate(athletePublicMatchHistoryProvider(widget.userId));
    // O indicador gira até o perfil chegar; o resto preenche em seguida.
    await ref.read(athleteProfileByIdProvider(widget.userId).future);
  }
}

class _PrivateBlocked extends StatelessWidget {
  const _PrivateBlocked({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'Voltar',
              onPressed: onBack,
              icon: Icon(Icons.arrow_back_rounded),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Este perfil é privado.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.themeColors.onSurfaceMuted),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
