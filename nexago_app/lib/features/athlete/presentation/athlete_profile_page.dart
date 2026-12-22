import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/ui/nexa_share.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/router/navigation_helpers.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../../core/ui/nexa_skeleton.dart';
import '../../arenas/domain/my_booking_item.dart';
import '../../arenas/domain/my_bookings_providers.dart';
import '../domain/athlete_booking_helpers.dart';
import '../domain/athlete_display_name.dart';
import '../domain/athlete_profile.dart';
import '../domain/athlete_profile_providers.dart';
import '../domain/athlete_public_profile_models.dart';
import '../domain/achievements/achievement_providers.dart';
import '../domain/gamification_models.dart';
import '../domain/gamification_providers.dart';
import '../domain/profile_completion_providers.dart';
import 'public_profile/athlete_public_profile_page.dart';
import 'widgets/athlete_profile_main_view.dart';
import 'widgets/gamification_feedback_sheet.dart';
import 'widgets/private_profile/athlete_profile_hero_cover.dart';
import 'widgets/private_profile/athlete_profile_hero_identity.dart';
import '../../arenas/presentation/arena_booking_navigation.dart';

/// Perfil do atleta.
///
/// Se [embedded] for true (ex.: aba do shell), não usa [Scaffold] próprio —
/// o pai fornece o layout; o conteúdo usa [context.themeColors.canvas].
class AthleteProfilePage extends ConsumerWidget {
  const AthleteProfilePage({
    super.key,
    this.embedded = false,
    this.viewedUserId,
  });

  final bool embedded;
  final String? viewedUserId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).valueOrNull;
    final viewed = viewedUserId?.trim();

    Widget bodyNotSignedIn(BuildContext ctx) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Faça login para ver seu perfil.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodyLarge?.copyWith(
                  color: context.themeColors.onSurfaceMuted,
                ),
          ),
        ),
      );
    }

    if (viewed != null && viewed.isNotEmpty) {
      final page = AthletePublicProfilePage(userId: viewed);
      if (embedded) {
        return ColoredBox(color: context.themeColors.canvas, child: page);
      }
      return Scaffold(
        backgroundColor: context.themeColors.canvas,
        body: page,
      );
    }

    final profileAsync = ref.watch(athleteProfileProvider);
    final bookingsAsync = ref.watch(myBookingsStreamProvider);
    final gamificationSummaryAsync = ref.watch(gamificationSummaryProvider);
    final badgesAsync = ref.watch(gamificationBadgesProvider);

    Widget bodyContent() {
      if (user == null) return bodyNotSignedIn(context);
      return NexaAsyncView<AthleteProfile?>(
        value: profileAsync,
        skeleton: const _AthleteProfileLoadingSkeleton(),
        errorTitle: 'Não foi possível carregar o perfil',
        onRetry: () => ref.invalidate(athleteProfileProvider),
        data: (doc) {
          final profile = doc ?? AthleteProfile.draft(user);
          return NexaAsyncView<List<MyBookingItem>>(
            value: bookingsAsync,
            skeleton: const _AthleteProfileLoadingSkeleton(),
            errorTitle: 'Não foi possível carregar reservas',
            onRetry: () => ref.invalidate(myBookingsStreamProvider),
            data: (bookings) => _AthleteProfileBody(
              embedded: embedded,
              profile: profile,
              email: user.email,
              totalBookings: _countCompletedBookings(bookings),
              nextBooking: findNextAthleteBooking(bookings),
              gamificationSummary: gamificationSummaryAsync.valueOrNull ??
                  GamificationSummary.initial(),
              badges: badgesAsync.valueOrNull ?? const <UserBadgeProgress>[],
              readOnly: false,
              onEdit: () => context.pushNamed(AppRouteNames.athleteProfileEdit),
              onOpenAgenda: () => openDiscoverAgendaTab(context, ref: ref),
              onOpenSettings: () =>
                  context.pushNamed(AppRouteNames.athleteSettings),
            ),
          );
        },
      );
    }

    if (embedded) {
      return ColoredBox(
        color: context.themeColors.canvas,
        child: bodyContent(),
      );
    }

    if (user == null) {
      return Scaffold(
        backgroundColor: context.themeColors.canvas,
        body: bodyNotSignedIn(context),
      );
    }

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: bodyContent(),
    );
  }
}

class _AthleteProfileBody extends ConsumerWidget {
  const _AthleteProfileBody({
    required this.embedded,
    required this.profile,
    required this.email,
    required this.totalBookings,
    required this.nextBooking,
    required this.gamificationSummary,
    required this.badges,
    this.readOnly = false,
    required this.onEdit,
    required this.onOpenAgenda,
    required this.onOpenSettings,
  });

  final bool embedded;
  final AthleteProfile profile;
  final String? email;
  final int totalBookings;
  final MyBookingItem? nextBooking;
  final GamificationSummary gamificationSummary;
  final List<UserBadgeProgress> badges;
  final bool readOnly;
  final VoidCallback onEdit;
  final VoidCallback onOpenAgenda;
  final VoidCallback onOpenSettings;

  Future<void> _shareProfile(
    BuildContext context,
    WidgetRef ref,
    AthleteProfile profile,
  ) async {
    final name = athleteDisplayName(profile);
    final url = athletePublicProfileUrl(profile);
    // Lidos antes da folha: a tela pode sair da árvore com ela aberta, e o
    // `ref` deixa de valer.
    final uid = ref.read(authProvider).valueOrNull?.uid;
    final gamification = ref.read(gamificationServiceProvider);
    final result = await nexaShareText(
      context,
      'Confira o perfil de $name no NexaGO. $url',
    );
    if (result.status == ShareResultStatus.dismissed) return;
    if (uid == null || uid.isEmpty) return;
    try {
      final feedback = await gamification.onProfileShared(userId: uid);
      if (!context.mounted) return;
      ref.invalidate(achievementsScreenStateProvider);
      ref.invalidate(gamificationBadgesProvider);
      ref.invalidate(gamificationSummaryProvider);
      if (feedback != null && feedback.xpGained > 0) {
        await showGamificationFeedbackSheet(context, feedback: feedback);
      }
    } catch (_) {
      // Nao bloqueia o compartilhamento quando a gamificacao falhar.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completion =
        readOnly ? null : ref.watch(profileCompletionStateProvider);
    final achievementsState =
        readOnly ? null : ref.watch(achievementsScreenStateProvider);

    return AthleteProfileMainView(
      profile: profile,
      embedded: embedded,
      readOnly: readOnly,
      totalBookings: totalBookings,
      nextBooking: nextBooking,
      gamificationSummary: gamificationSummary,
      badges: badges,
      achievementsState: achievementsState,
      profileCompletion: completion,
      onBack: () => popOrGo(context, AppRoutes.discover),
      onEdit: onEdit,
      onShare: readOnly ? () {} : () => _shareProfile(context, ref, profile),
      onOpenSettings: readOnly ? null : onOpenSettings,
      showSettingsBadge: !profile.onboardingCompleted,
      onCompleteProfile: () =>
          context.pushNamed(AppRouteNames.athleteCompleteProfile),
      onOpenAgenda: onOpenAgenda,
      onOpenAchievements: readOnly
          ? () {}
          : () => context.pushNamed(AppRouteNames.athleteAchievements),
      onOpenMatchHistory: readOnly
          ? null
          : () => context.pushNamed(AppRouteNames.athleteMatchHistory),
      onOpenPartner: (userId) => context.pushNamed(
        AppRouteNames.athleteProfile,
        queryParameters: {'userId': userId},
      ),
      onOpenLevels: readOnly
          ? null
          : () => context.pushNamed(AppRouteNames.athleteSportsLevels),
      onInvite: readOnly
          ? null
          : () => context.pushNamed(AppRouteNames.athleteReferral),
      onOpenRanking: readOnly
          ? null
          : () => context.pushNamed(AppRouteNames.athleteRanking),
    );
  }
}

int _countCompletedBookings(List<MyBookingItem> bookings) {
  return bookings.where((b) {
    final s = b.rawStatus.trim().toLowerCase();
    return s != 'canceled' && s != 'cancelled';
  }).length;
}

/// Skeleton de loading na forma da tela: capa colada no topo, avatar em cima
/// dela, nome, faixa de números e dois cartões.
class _AthleteProfileLoadingSkeleton extends StatelessWidget {
  const _AthleteProfileLoadingSkeleton();

  static const _contentMaxWidth = 420.0;

  /// Quanto o avatar sobe na capa, como no topo real.
  static const _avatarOverlap = 96.0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando perfil',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final coverHeight =
              AthleteProfileHeroCover.heightFor(constraints.maxWidth);
          return SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Stack(
              children: [
                NexaSkeleton(
                  width: double.infinity,
                  height: coverHeight,
                  radius: BorderRadius.zero,
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    coverHeight - _avatarOverlap,
                    AppSpacing.screenH,
                    AppSpacing.screenH,
                  ),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: _contentMaxWidth),
                      child: _content(context),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      children: [
        // Disco do canvas por baixo: o esqueleto é translúcido e deixaria a
        // borda da capa aparecer no meio do avatar.
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.themeColors.canvas,
            shape: BoxShape.circle,
          ),
          child: const NexaSkeleton.circle(
            size: AthleteProfileHeroAvatar.size,
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        const NexaSkeleton(width: 180, height: 24),
        const SizedBox(height: AppSpacing.md),
        const NexaSkeleton(width: 140),
        const SizedBox(height: AppSpacing.xxxl),
        const Row(
          children: [
            Expanded(child: _StatSkeleton()),
            Expanded(child: _StatSkeleton()),
            Expanded(child: _StatSkeleton()),
            Expanded(child: _StatSkeleton()),
          ],
        ),
        const SizedBox(height: AppSpacing.xxxl),
        const NexaSkeleton(
          width: double.infinity,
          height: 88,
          radius: AppRadii.lgAll,
        ),
        const SizedBox(height: AppSpacing.md),
        const NexaSkeleton(
          width: double.infinity,
          height: 148,
          radius: AppRadii.lgAll,
        ),
      ],
    );
  }
}

class _StatSkeleton extends StatelessWidget {
  const _StatSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        NexaSkeleton(width: 40, height: 28),
        SizedBox(height: AppSpacing.sm),
        NexaSkeleton(width: 48, height: 10),
      ],
    );
  }
}
