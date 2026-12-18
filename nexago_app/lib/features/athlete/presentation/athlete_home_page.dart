import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_bottom_nav_bar.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../../core/ui/trailing_gap_if_visible.dart';
import '../../../core/ui/nexa_skeleton.dart';
import '../../arenas/domain/booking_story.dart';
import '../../arenas/domain/my_booking_item.dart';
import '../../arenas/domain/my_bookings_providers.dart';
import '../../arenas/presentation/booking_story_page.dart';
import '../../cashback/presentation/widgets/cashback_balance_pill.dart';
import '../../tournaments/data/my_tournament_registrations_repository.dart';
import '../../tournaments/data/tournament_partner_invite_service.dart';
import '../../tournaments/domain/registration_progress_logic.dart';
import '../../tournaments/domain/tournament_registration_navigation.dart';
import '../../athlete_training/presentation/widgets/athlete_training_home_entry.dart';
import '../../blog/presentation/widgets/home_blog_section.dart';
import '../../home_banners/presentation/widgets/home_news_section.dart';
import '../../athlete_plus/presentation/widgets/athlete_plus_waitlist_card.dart';
import '../../messages/application/messages_providers.dart';
import '../domain/athlete_booking_helpers.dart';
import '../domain/athlete_display_name.dart';
import '../domain/athlete_home_taglines.dart';
import '../domain/athlete_home_dashboard_logic.dart';
import '../domain/athlete_home_registration_progress_providers.dart';
import '../domain/athlete_notifications_providers.dart';
import '../domain/athlete_profile_providers.dart';
import '../domain/athlete_shell_providers.dart';
import '../domain/booking_played_today.dart';
import '../domain/gamification_providers.dart';
import '../domain/sand_rank/sand_rank_providers.dart';
import '../domain/match_history/athlete_match_history_providers.dart';
import 'booking_details_page.dart';
import 'widgets/athlete_home/athlete_account_sheet.dart';
import 'widgets/athlete_home/athlete_home_tour.dart';
import 'widgets/athlete_home/athlete_home_competitions_section.dart';
import 'widgets/athlete_home/athlete_home_evolution_chart.dart';
import 'widgets/athlete_home/athlete_home_focus_card.dart';
import 'widgets/athlete_home/athlete_home_following_matches_section.dart';
import 'widgets/athlete_profile_avatar.dart';
import 'sand_rank/widgets/sand_rank_avatar_frame.dart';
import 'widgets/athlete_home/athlete_home_next_reservation_card.dart';
import 'widgets/athlete_home/athlete_home_pending_rail.dart';
import 'widgets/athlete_home/athlete_home_top_bar.dart';
import 'widgets/athlete_home/athlete_home_registration_tracker.dart';
import 'widgets/athlete_home/athlete_home_shortcuts_grid.dart';
import '../../arenas/presentation/arena_booking_navigation.dart';
import '../../year_recap/presentation/widgets/year_recap_home_card.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../birthday_gift/presentation/widgets/birthday_gift_home_card.dart';

/// Aba Início do atleta, com cara de app: topo com avatar e anel de XP →
/// "Agora" (Modo Focus no dia do evento, próximo treino, próxima reserva) →
/// "Pra resolver" (cobranças, convites, avaliações, pagamentos, feedback, numa
/// faixa que desliza) → inscrição em andamento → atalhos → cards do momento e
/// novidades → acompanhando → torneios e ligas → evolução → blog. Cards sem
/// moldura, cor por função, Sora só em títulos e números.
class AthleteHomePage extends ConsumerWidget {
  const AthleteHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Único watch de topo: é o gate do NexaAsyncView (skeleton/erro/dados).
    // Os demais providers da página são lidos dentro de Consumers por
    // seção — assim uma emissão de notificações/reservas/missões/etc. não
    // reconstrói a CustomScrollView inteira (~15 seções, gráfico, carrossel
    // de imagens) a cada tick, inclusive durante o gesto de scroll.
    final summaryAsync = ref.watch(gamificationSummaryProvider);

    return SafeArea(
      top: false,
      bottom: false,
      child: ColoredBox(
        color: context.themeColors.canvas,
        child: NexaAsyncView(
          value: summaryAsync,
          onRetry: () => ref.invalidate(gamificationSummaryProvider),
          skeleton: const _AthleteHomeSkeleton(),
          data: (summary) {
            final bottomClearance = nexaBottomNavBarHeight(context) +
                MediaQuery.viewPaddingOf(context).bottom +
                16;

            return CustomScrollView(
              controller: ref
                  .watch(athleteShellScrollRegistryProvider)
                  .controllerFor(0),
              slivers: [
                // Topo de app: avatar com anel de XP, saudação e ações. Rola
                // junto com o conteúdo, sem arte de fundo.
                SliverToBoxAdapter(
                  child: Consumer(
                    builder: (context, ref, _) {
                      final profile =
                          ref.watch(athleteProfileProvider).valueOrNull;
                      final unreadNotifications = ref.watch(
                        athleteUnreadNotificationsCountProvider,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AthleteHomeTopBar(
                            name: _firstName(
                              profile != null
                                  ? athleteDisplayName(profile)
                                  : 'Atleta',
                            ),
                            // Piada do esporte do atleta, uma por dia.
                            tagline: athleteHomeTaglineFor(
                              sport: profile?.primarySportFirestoreId ??
                                  profile?.sport,
                              now: DateTime.now(),
                              seed: profile?.id ?? '',
                            ),
                            xpProgress: summary.xpInCurrentLevel / _xpPerLevel,
                            // O avatar é a ÚNICA entrada para o perfil e os
                            // ajustes em todas as cinco abas.
                            avatar: AthleteHomeTourAnchor(
                              target: AthleteHomeTourTarget.account,
                              child: _HeroAvatar(
                                initials: profile != null
                                    ? athleteInitials(profile)
                                    : '?',
                                imageUrl: profile?.avatarUrl,
                                sandRankEnabled: ref
                                        .watch(sandRankEnabledProvider)
                                        .valueOrNull ??
                                    false,
                                sandRankFrameId: ref
                                    .watch(sandRankCosmeticsProvider)
                                    .valueOrNull
                                    ?.frameId,
                              ),
                            ),
                            // Menu da conta: perfil, configurações e trocar
                            // papel. Avatar e saudação são um alvo só, com a
                            // seta ⌄ dizendo que abre menu.
                            onIdentityTap: () => openAthleteAccountMenu(
                              context,
                              ref,
                              origin: 'inicio',
                            ),
                            identitySemanticLabel:
                                athleteAccountMenuSemanticLabel,
                            actions: _HeroActions(
                              unreadNotifications: unreadNotifications,
                            ),
                          ),
                          // Desafios e cashback: o cashback some sozinho com o
                          // recurso desligado ou sem saldo.
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.screenH,
                              14,
                              AppSpacing.screenH,
                              20,
                            ),
                            child: Row(
                              children: [
                                _HeroXpPill(
                                  current: summary.xpInCurrentLevel,
                                  goal: _xpPerLevel,
                                  onTap: () => context.pushNamed(
                                    AppRouteNames.athleteQuest,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                const CashbackHeroPillSlot(),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                SliverNexaContentWidth(
                    sliver: SliverPadding(
                  padding: EdgeInsets.only(bottom: bottomClearance),
                  sliver: SliverList.list(
                    children: [
                      // "Agora": o que tem hora marcada (Modo Focus no dia do
                      // evento, próximo treino, próxima reserva); 12 entre
                      // eles e o respiro de seção só quando algum aparece.
                      TrailingGapIfVisible(
                        gap: AppSpacing.sectionGap - _dynamicCardGap,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Dia do evento: o card do Modo Focus vem antes de tudo.
                            // Fora do dia (ou eliminado), some sem deixar vão.
                            const AthleteHomeFocusCard(
                              bottomGap: _dynamicCardGap,
                            ),
                            // Próximo treino com o professor (aula da turma ou
                            // particular). Some para quem não treina. O convite
                            // de CT e o feedback novo vão para "Pra resolver".
                            const AthleteTrainingHomeEntry(
                              bottomGap: _dynamicCardGap,
                              showPendingItems: false,
                            ),
                            // Próxima reserva: sem reserva (ou carregando) não
                            // aparece nem deixa vão — o atalho Reservar já cobre.
                            Consumer(
                              builder: (context, ref, _) {
                                final bookings = ref
                                        .watch(myBookingsStreamProvider)
                                        .valueOrNull ??
                                    [];
                                final now = DateTime.now();
                                final nextBooking = findNextAthleteBooking(
                                  bookings,
                                  now: now,
                                );
                                if (nextBooking == null) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.screenH,
                                    0,
                                    AppSpacing.screenH,
                                    _dynamicCardGap,
                                  ),
                                  child: AthleteHomeNextReservationCard(
                                    key: const Key('home-next-booking'),
                                    booking: nextBooking,
                                    now: now,
                                    // Compacto na Início; a seta expande.
                                    initiallyExpanded: false,
                                    onDetailsTap: () => _openBookingDetails(
                                      context,
                                      nextBooking,
                                    ),
                                    onReserveTap: () =>
                                        openCourtBookingTab(ref.read),
                                    onStoryTap: isBookingStoryShareable(
                                            nextBooking.rawStatus)
                                        ? () => openBookingStory(
                                              context,
                                              BookingStoryArgs.fromBooking(
                                                  nextBooking),
                                            )
                                        : null,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      // Pra resolver: cobrança vencida, convites, avaliações,
                      // pagamento de inscrição e feedback do professor numa
                      // faixa só, do mais urgente ao menos.
                      const AthleteHomePendingRail(),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.screenH,
                        ),
                        child: _HomeRegistrationTrackerSection(),
                      ),
                      // Atalhos abaixo do que pede ação.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenH,
                          0,
                          AppSpacing.screenH,
                          AppSpacing.sectionGap,
                        ),
                        child: AthleteHomeShortcutsGrid(
                          onReserveTap: () => openCourtBookingTab(ref.read),
                        ),
                      ),
                      // Aniversário: o presente da nexaGO enquanto vale.
                      // Sem presente, some.
                      const BirthdayGiftHomeCard(),
                      // Novidades do app (backoffice): segundo assunto da
                      // Home, logo abaixo dos atalhos. Sem novidade, some.
                      const HomeNewsSection(),
                      // Retrospectiva anual: só com a campanha ligada em
                      // `appConfig/yearRecap`.
                      const YearRecapHomeCard(),
                      // nexaGO+ (lista de espera): só com a flag e enquanto
                      // o atleta não respondeu.
                      const AthletePlusWaitlistCard(),
                      const AthleteHomeFollowingMatchesSection(),
                      const AthleteHomeCompetitionsSection(),
                      // Loja: sem card na Home — fica na aba da barra.
                      // NexaSquad: na Home, só o atalho da linha de atalhos
                      // (o card segue no perfil).
                      // Evolução só quando há histórico de partidas — evita
                      // card vazio para quem ainda não jogou.
                      Consumer(
                        builder: (context, ref, _) {
                          final matches = ref
                                  .watch(
                                    currentAthleteMatchHistoryBundleProvider,
                                  )
                                  .valueOrNull
                                  ?.matches ??
                              const [];
                          if (matches.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          final evolution = buildAthleteEvolutionSeries(
                            matches: matches,
                            now: DateTime.now(),
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.screenH,
                                ),
                                child: AthleteHomeEvolutionChart(
                                  series: evolution,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sectionGap),
                            ],
                          );
                        },
                      ),
                      // Blog: os posts mais recentes; sem post, some.
                      const HomeBlogSection(),
                      // Mesmo racional dos convites: comunidade vazia não
                      // deixa gap duplo entre evolução e missões.
                      // Consumer(
                      //   builder: (context, ref, _) {
                      //     final hasCommunityItems =
                      //         (ref.watch(communityFeedProvider).valueOrNull ??
                      //                 const [])
                      //             .isNotEmpty;
                      //     if (!hasCommunityItems) {
                      //       return const SizedBox.shrink();
                      //     }
                      //     return Column(
                      //       crossAxisAlignment: CrossAxisAlignment.stretch,
                      //       children: [
                      //         Padding(
                      //           padding: const EdgeInsets.symmetric(
                      //             horizontal: AppSpacing.screenH,
                      //           ),
                      //           child: AthleteHomeCommunitySection(
                      //             // Com a Loja na barra, a Comunidade não é
                      //             // mais aba: abre a página própria.
                      //             onViewAll: () =>
                      //                 ref.read(storeEnabledProvider)
                      //                 ? context.pushNamed(
                      //                     AppRouteNames.community,
                      //                   )
                      //                 : _goToTab(
                      //                     ref,
                      //                     athleteShellCommunityTabIndex,
                      //                   ),
                      //           ),
                      //         ),
                      //         const SizedBox(height: AppSpacing.sectionGap),
                      //       ],
                      //     );
                      //   },
                      // ),
                      // Padding(
                      //   padding: const EdgeInsets.symmetric(
                      //     horizontal: AppSpacing.screenH,
                      //   ),
                      //   child: Consumer(
                      //     builder: (context, ref, _) {
                      //       final missions = ref
                      //           .watch(dailyMissionsProvider)
                      //           .valueOrNull;
                      //       return AthleteHomeDailyMissionsSection(
                      //         missions: missions,
                      //         onViewAll: () =>
                      //             context.pushNamed(AppRouteNames.athleteQuest),
                      //         onMissionTap: (mission) =>
                      //             navigateForDailyMission(
                      //               context,
                      //               ref,
                      //               mission,
                      //             ),
                      //       );
                      //     },
                      //   ),
                      // ),
                    ],
                  ),
                )),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Detalhes da reserva (tela cheia) — sem passar pela lista de Minhas reservas.
  static void _openBookingDetails(BuildContext context, MyBookingItem booking) {
    final start = parseBookingStartAt(booking);
    if (start == null) {
      openDiscoverAgendaTab(context);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingDetailsPage(
          bookingId: booking.id,
          arenaId: booking.arenaId,
          arenaName: booking.arenaName,
          courtName: booking.courtName ?? '',
          startAt: start,
          endAt:
              parseBookingEndAt(booking) ?? start.add(const Duration(hours: 1)),
          status: booking.rawStatus,
          confirmedParticipants: booking.confirmedParticipants,
          amountReais: booking.amountReais,
          paymentType: booking.paymentType,
        ),
      ),
    );
  }
}

/// Tracker de inscrições em andamento — some quando não há nada pendente.
/// O espaçamento da seção mora aqui pra lista vazia não deixar buraco.
class _HomeRegistrationTrackerSection extends ConsumerStatefulWidget {
  const _HomeRegistrationTrackerSection();

  @override
  ConsumerState<_HomeRegistrationTrackerSection> createState() =>
      _HomeRegistrationTrackerSectionState();
}

class _HomeRegistrationTrackerSectionState
    extends ConsumerState<_HomeRegistrationTrackerSection> {
  bool _cancelling = false;

  void _continueRegistration(RegistrationProgress item) {
    context.pushNamed(
      AppRouteNames.tournamentRegistration,
      pathParameters: {'tournamentId': item.tournamentId},
      queryParameters: registrationProgressResumeParams(item),
    );
  }

  /// Só chega aqui item com `canCancel` (nenhum pagamento); o backend
  /// revalida e recusa paga/meio-paga.
  Future<void> _cancelRegistration(RegistrationProgress item) async {
    if (_cancelling) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar inscrição?'),
        content: Text(
          'Sua vaga no ${item.tournamentName} (${item.categoryName}) será '
          'liberada e outro atleta poderá se inscrever.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancelar inscrição'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _cancelling = true);
    try {
      await ref
          .read(tournamentPartnerInviteServiceProvider)
          .cancelRegistration(item.registrationId);
      if (!mounted) return;
      showAppSnackBar(context, 'Inscrição cancelada.');
      ref.invalidate(myTournamentRegistrationsProvider);
      ref.invalidate(athleteHomeInProgressRegistrationsProvider);
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items =
        ref.watch(athleteHomeInProgressRegistrationsProvider).valueOrNull ??
            const <RegistrationProgress>[];
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sectionGap),
      child: AthleteHomeRegistrationTracker(
        items: items,
        onContinue: _continueRegistration,
        onCancel: _cancelRegistration,
      ),
    );
  }
}

class _AthleteHomeSkeleton extends StatelessWidget {
  const _AthleteHomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          MediaQuery.paddingOf(context).top,
          AppSpacing.screenH,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            SizedBox(height: AppSpacing.lg),
            NexaSkeleton(width: 160, height: 20),
            SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: NexaSkeleton(height: 96, radius: AppRadii.lgAll),
                ),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: NexaSkeleton(height: 96, radius: AppRadii.lgAll),
                ),
              ],
            ),
            SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: NexaSkeleton(height: 96, radius: AppRadii.lgAll),
                ),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: NexaSkeleton(height: 96, radius: AppRadii.lgAll),
                ),
              ],
            ),
            SizedBox(height: AppSpacing.sectionGap),
            NexaSkeleton(width: 200, height: 16),
            SizedBox(height: AppSpacing.md),
            NexaSkeleton(height: 148, radius: AppRadii.lgAll),
          ],
        ),
      ),
    );
  }
}

/// Espaço entre os cards dinâmicos do topo da Home (convites, treino,
/// reserva) — mais justo que o respiro entre seções.
const double _dynamicCardGap = AppSpacing.md;

/// XP de cada nível: enche o anel do avatar e a pílula dos Desafios.
const int _xpPerLevel = 100;

/// Primeiro nome do atleta, mesma regra que o header antigo usava.
String _firstName(String displayName) {
  final parts = displayName.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return 'Atleta';
  return parts.first;
}

/// Mensagens com os professores e sino: dois botões redondos, sem moldura.
class _HeroActions extends ConsumerWidget {
  const _HeroActions({required this.unreadNotifications});

  final int unreadNotifications;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadMessages = ref.watch(unreadMessagesCountProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _HeroActionButton(
          key: const Key('athlete-home-messages'),
          icon: Icons.chat_bubble_outline_rounded,
          iconSize: 20,
          semanticLabel: 'Mensagens',
          unreadCount: unreadMessages,
          onTap: () => context.pushNamed(AppRouteNames.athleteMessages),
        ),
        const SizedBox(width: 8),
        AthleteHomeTourAnchor(
          target: AthleteHomeTourTarget.notifications,
          child: _HeroActionButton(
            key: const Key('athlete-home-notifications'),
            icon: Icons.notifications_outlined,
            iconSize: 22,
            semanticLabel: 'Notificações',
            unreadCount: unreadNotifications,
            onTap: () => context.pushNamed(AppRouteNames.athleteNotifications),
          ),
        ),
      ],
    );
  }
}

class _HeroActionButton extends StatelessWidget {
  const _HeroActionButton({
    super.key,
    required this.icon,
    required this.iconSize,
    required this.semanticLabel,
    required this.unreadCount,
    required this.onTap,
  });

  final IconData icon;
  final double iconSize;
  final String semanticLabel;
  final int unreadCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      color: colors.surfaceRaised,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                icon,
                size: iconSize,
                color: colors.onSurface,
                semanticLabel: semanticLabel,
              ),
              if (unreadCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: _HeroNotificationBadge(count: unreadCount),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Contador de não lidas, com um anel da cor do fundo para descolar do botão.
class _HeroNotificationBadge extends StatelessWidget {
  const _HeroNotificationBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.brand,
        borderRadius: AppRadii.smAll,
        border: Border.all(color: context.themeColors.canvas, width: 2),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: AppColors.black,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

/// Pílula de XP do hero — leva aos Desafios, como levava no header.
class _HeroXpPill extends StatefulWidget {
  const _HeroXpPill({
    required this.current,
    required this.goal,
    required this.onTap,
  });

  final int current;
  final int goal;
  final VoidCallback onTap;

  @override
  State<_HeroXpPill> createState() => _HeroXpPillState();
}

class _HeroXpPillState extends State<_HeroXpPill> {
  var _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Ver seus Desafios',
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Material(
          color: context.themeColors.surfaceRaised,
          borderRadius: AppRadii.pillAll,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: _setPressed,
            borderRadius: AppRadii.pillAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.bolt_rounded,
                    size: 16,
                    color: context.themeColors.brandText,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${widget.current}/${widget.goal}',
                    style: AppTypography.titleS.copyWith(
                      color: context.themeColors.onSurface,
                      fontSize: 13,
                    ),
                  ),
                  // Só o "30/100" não dizia pra onde a pílula levava.
                  const SizedBox(width: 6),
                  Text(
                    'Desafios',
                    style: AppTypography.ui(
                      color: context.themeColors.onSurfaceMuted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: context.themeColors.onSurfaceMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Avatar do hero, com a moldura do Sand Rank quando ele está ligado. Sem o
/// escudo de nível no canto (pedido do dono): o nível já aparece no perfil e
/// na pílula de XP. O toque é do topo ([AthleteHomeTopBar.onIdentityTap]):
/// avatar e nome abrem o menu da conta juntos.
class _HeroAvatar extends StatelessWidget {
  const _HeroAvatar({
    required this.initials,
    required this.sandRankEnabled,
    this.imageUrl,
    this.sandRankFrameId,
  });

  static const double _avatarSize = 46;

  final String initials;
  final String? imageUrl;
  final bool sandRankEnabled;
  final String? sandRankFrameId;

  @override
  Widget build(BuildContext context) {
    final avatar = AthleteProfileAvatar(
      size: _avatarSize,
      initials: initials,
      imageUrl: imageUrl,
    );
    return KeyedSubtree(
      key: const Key('athlete-home-avatar'),
      child: sandRankEnabled
          ? SandRankAvatarFrame(
              frameId: sandRankFrameId,
              size: _avatarSize,
              child: avatar,
            )
          : avatar,
    );
  }
}
