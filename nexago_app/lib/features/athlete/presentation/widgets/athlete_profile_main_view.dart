import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';

import '../../domain/achievements/achievement_status.dart';
import '../../domain/athlete_profile.dart';
import '../../domain/athlete_profile_stats_providers.dart';
import '../../domain/gamification_models.dart';
import '../../domain/profile_completion_models.dart';
import 'athlete_profile_section_header.dart';
import 'match_history/athlete_profile_history_section.dart';
import 'private_profile/athlete_profile_complete_row.dart';
import 'private_profile/athlete_profile_hero.dart';
import 'private_profile/athlete_profile_highlight_tiles.dart';
import 'private_profile/athlete_profile_more_group.dart';
import 'private_profile/athlete_profile_next_booking_card.dart';
import 'private_profile/athlete_profile_partners_strip.dart';
import 'private_profile/athlete_profile_pinned_bar.dart';
import 'private_profile/athlete_profile_stats_strip.dart';

const double _contentMaxWidth = 420;
const double _statsGap = 26;
const _sidePadding = EdgeInsets.symmetric(horizontal: AppSpacing.screenH);
const _sectionGap = EdgeInsets.only(top: AppSpacing.sectionGap);

/// Perfil privado do atleta: capa e identidade no topo, seções embaixo.
///
/// A capa passa por baixo da barra de status, então o pai não pode pôr
/// `SafeArea` em cima desta view.
class AthleteProfileMainView extends StatelessWidget {
  const AthleteProfileMainView({
    super.key,
    required this.profile,
    required this.embedded,
    required this.readOnly,
    required this.totalBookings,
    required this.nextBooking,
    required this.gamificationSummary,
    required this.badges,
    this.achievementsState,
    this.profileCompletion,
    this.onBack,
    required this.onEdit,
    required this.onShare,
    this.onOpenSettings,
    this.showSettingsBadge = true,
    required this.onCompleteProfile,
    required this.onOpenAgenda,
    required this.onOpenAchievements,
    this.onOpenMatchHistory,
    required this.onOpenPartner,
    this.onOpenLevels,
    this.onInvite,
    this.onOpenRanking,
  });

  final AthleteProfile profile;
  final bool embedded;
  final bool readOnly;
  final int totalBookings;
  final MyBookingItem? nextBooking;
  final GamificationSummary gamificationSummary;
  final List<UserBadgeProgress> badges;
  final AchievementsScreenState? achievementsState;
  final ProfileCompletionState? profileCompletion;
  final VoidCallback? onBack;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback? onOpenSettings;
  final bool showSettingsBadge;
  final VoidCallback onCompleteProfile;
  final VoidCallback onOpenAgenda;
  final VoidCallback onOpenAchievements;
  final VoidCallback? onOpenMatchHistory;
  final ValueChanged<String> onOpenPartner;
  final VoidCallback? onOpenLevels;
  final VoidCallback? onInvite;
  final VoidCallback? onOpenRanking;

  @override
  Widget build(BuildContext context) {
    final openHistory = readOnly ? null : onOpenMatchHistory;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ColoredBox(
      color: context.themeColors.canvas,
      child: AthleteProfilePinnedBarHost(
        profile: profile,
        onBack: embedded ? null : onBack,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hero(context),
                  ..._summary(),
                  ..._booking(),
                  _Section(
                    top: AppSpacing.md,
                    child: AthleteProfileHighlightTiles(
                      achievementsState: achievementsState,
                      badges: badges,
                      readOnly: readOnly,
                      onOpenAchievements: onOpenAchievements,
                      onOpenRanking: onOpenRanking,
                    ),
                  ),
                  if (openHistory != null)
                    _Section(
                      child: AthleteProfileHistorySection(
                        onViewAll: openHistory,
                        padding: _sectionGap,
                      ),
                    ),
                  _PartnersSection(onOpenPartner: onOpenPartner),
                  if (!readOnly)
                    _Section(
                      top: AppSpacing.sectionGap,
                      child: AthleteProfileMoreGroup(
                        onOpenSettings: onOpenSettings,
                      ),
                    ),
                  // Folga da barra de gestos ou, em aba, da barra de abas.
                  SizedBox(height: AppSpacing.xxl + bottomInset),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) => AthleteProfileHero(
    profile: profile,
    xp: gamificationSummary.xp,
    embedded: embedded,
    readOnly: readOnly,
    showSettingsBadge: showSettingsBadge,
    onShare: onShare,
    onEdit: onEdit,
    onBack: onBack,
    onOpenSettings: onOpenSettings,
    onOpenLevels: onOpenLevels,
    onInvite: onInvite,
    onOpenElo: readOnly
        ? null
        : () => context.pushNamed(
            AppRouteNames.athleteHowItWorks,
            queryParameters: const {'aba': 'elo'},
          ),
  );

  List<Widget> _summary() {
    final completion = profileCompletion;
    return [
      const _Section(top: _statsGap, child: AthleteProfileStatsStrip()),
      if (!readOnly && completion != null && !completion.allComplete)
        _Section(
          top: AppSpacing.lg,
          child: AthleteProfileCompleteRow(
            stepsDone: completion.completedCount,
            stepsTotal: ProfileCompletionState.totalSteps,
            xpBonus: completion.remainingXp,
            onTap: onCompleteProfile,
          ),
        ),
    ];
  }

  List<Widget> _booking() => [
    _Section(
      top: AppSpacing.xl,
      child: AthleteProfileSectionHeader(
        title: 'Próxima reserva',
        trailing: 'AGENDA',
        onTrailingTap: readOnly ? null : onOpenAgenda,
        trailingBrand: true,
      ),
    ),
    _Section(
      child: AthleteProfileNextBookingCard(
        booking: nextBooking,
        readOnly: readOnly,
        onTap: onOpenAgenda,
      ),
    ),
  ];
}

/// Coluna central: margem lateral da tela e largura máxima de leitura.
class _Section extends StatelessWidget {
  const _Section({required this.child, this.top = 0});

  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top) + _sidePadding,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}

/// "Joga com": só existe com parceiro carregado. Um esqueleto que some para
/// quem não tem parceiros faria o grupo final pular sob o dedo.
class _PartnersSection extends ConsumerWidget {
  const _PartnersSection({required this.onOpenPartner});

  final ValueChanged<String> onOpenPartner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partners = ref.watch(currentAthletePlayPartnersProvider);
    final isEmpty = partners.valueOrNull?.isEmpty ?? true;
    if (partners.hasError || isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Section(
          top: AppSpacing.sectionGap,
          child: AthleteProfileSectionHeader(title: 'Joga com'),
        ),
        LayoutBuilder(
          // A rolagem vai até a borda da tela; o recuo alinha o começo dela
          // com a coluna central, que em tela larga não encosta na margem.
          builder: (context, constraints) => AthleteProfilePartnersStrip(
            onOpenPartner: onOpenPartner,
            edgePadding: math.max(
              AppSpacing.screenH,
              (constraints.maxWidth - _contentMaxWidth) / 2,
            ),
          ),
        ),
      ],
    );
  }
}
