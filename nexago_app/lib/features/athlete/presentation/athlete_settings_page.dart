import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_app_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_news/presentation/widgets/app_news_settings_tile.dart';
import '../../../core/auth/account_deletion_error.dart';
import '../../../core/auth/account_deletion_service.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/active_role_providers.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_mode_provider.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../auth/auth_legal_urls.dart';
import '../../auth/presentation/role_selection_page.dart';
import '../../arenas/domain/my_bookings_providers.dart';
import '../../cashback/presentation/widgets/cashback_settings_tile.dart';
import '../../weather/presentation/widgets/weather_credits_settings_tile.dart';
import '../../tournaments/presentation/focus/widgets/focus_auto_open_settings_tile.dart';
import '../../center_coach/presentation/widgets/center_coach_settings_group.dart';
import '../../professor_links/presentation/widgets/professor_links_settings_group.dart';
import '../domain/achievements/achievement_providers.dart';
import '../domain/athlete_profile.dart';
import '../domain/athlete_display_name.dart';
import '../domain/athlete_profile_providers.dart';
import '../domain/gamification_models.dart';
import '../domain/gamification_providers.dart';
import '../domain/match_history/athlete_match_history_providers.dart';
import 'widgets/athlete_settings/athlete_appearance_sheet.dart';
import 'widgets/athlete_settings/athlete_settings_group.dart';
import 'widgets/athlete_settings/athlete_settings_helpers.dart';
import 'widgets/athlete_settings/athlete_settings_profile_card.dart';
import '../../arenas/presentation/arena_booking_navigation.dart';
import '../../../core/layout/nexa_content_width.dart';

/// Configurações do atleta (protótipo 13).
class AthleteSettingsPage extends ConsumerStatefulWidget {
  const AthleteSettingsPage({super.key});

  @override
  ConsumerState<AthleteSettingsPage> createState() =>
      _AthleteSettingsPageState();
}

class _AthleteSettingsPageState extends ConsumerState<AthleteSettingsPage> {
  void _popOrDiscover() => popOrGo(context, AppRoutes.discover);

  Future<void> _signOut() async {
    await ref.read(appSignOutProvider)();
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir conta?'),
        content: const Text(
          'Esta ação é permanente. Seus dados de perfil, preferências e '
          'notificações serão apagados e você perderá o acesso à conta. '
          'Registros de torneios e pagamentos podem ser retidos por exigência '
          'legal. Não é possível desfazer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir minha conta'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Bloqueia a tela durante a exclusão (ação irreversível).
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await ref.read(accountDeletionServiceProvider).deleteOwnAccount();
      // Conta de auth já removida no servidor; limpa a sessão local.
      await ref.read(appSignOutProvider)();
      // O guard de auth redireciona para o login ao detectar a sessão nula.
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop(); // fecha o progresso
      showAppSnackBar(
        context,
        friendlyAccountDeletionError(e),
        isError: true,
      );
    }
  }

  Future<void> _openLegalSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.themeColors.surfaceSheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text('Termos de uso'),
                onTap: () {
                  Navigator.pop(ctx);
                  _launchUrl(AuthLegalUrls.termsUrl);
                },
              ),
              ListTile(
                title: Text('Política de privacidade'),
                onTap: () {
                  Navigator.pop(ctx);
                  _launchUrl(AuthLegalUrls.privacyUrl);
                },
              ),
              SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showAppSnackBar(context, 'Não foi possível abrir o link.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = ref.watch(authProvider).valueOrNull;
    final profileAsync = ref.watch(athleteProfileProvider);
    final summary = ref.watch(gamificationSummaryProvider).valueOrNull ??
        GamificationSummary.initial();
    final achievements = ref.watch(achievementsScreenStateProvider);
    final bookings =
        ref.watch(myBookingsStreamProvider).valueOrNull ?? const [];

    if (user == null) {
      return Scaffold(
        backgroundColor: context.themeColors.canvas,
        appBar: _settingsAppBar(theme, onBack: _popOrDiscover),
        body: Center(
          child: Text(
            'Faça login para ver as configurações.',
            style: TextStyle(color: context.themeColors.onSurfaceMuted),
          ),
        ),
      );
    }

    final profile = profileAsync.valueOrNull ?? AthleteProfile.draft(user);
    final matchHistorySubtitle = ref.watch(
      athleteMatchHistorySettingsSubtitleProvider,
    );
    final themePreference = ref.watch(appThemeModePreferenceProvider);
    final canSwitchRole = ref.watch(hasMultipleMobileRolesProvider);
    final viewData = buildAthleteSettingsViewData(
      profile: profile,
      email: user.email,
      summary: summary,
      achievements: achievements,
      bookings: bookings,
    );

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      appBar: _settingsAppBar(theme, onBack: _popOrDiscover),
      body: SafeArea(
        child: NexaReadableInset(
            builder: (_, inset) => ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AthleteSettingsTokens.horizontalPadding,
                    8,
                    AthleteSettingsTokens.horizontalPadding,
                    32,
                  ).add(EdgeInsets.symmetric(horizontal: inset)),
                  children: [
                    AthleteSettingsProfileCard(
                      name: athleteDisplayName(profile),
                      secondaryName: athleteSecondaryLine(profile),
                      email: user.email,
                      avatarUrl: profile.avatarUrl,
                      isLoading:
                          profileAsync.isLoading && profileAsync.value == null,
                      onEdit: () =>
                          context.pushNamed(AppRouteNames.athleteProfileEdit),
                    ),
                    SizedBox(height: AthleteSettingsTokens.sectionGap),
                    AthleteSettingsGroup(
                      sectionLabel: 'CONTA',
                      children: [
                        AthleteSettingsTile(
                          icon: Icons.person_outline_rounded,
                          title: 'Editar perfil',
                          subtitle: viewData.profileSubtitle,
                          onTap: () => context
                              .pushNamed(AppRouteNames.athleteProfileEdit),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          icon: Icons.sports_volleyball_rounded,
                          title: 'Esportes e níveis',
                          subtitle: viewData.sportsLevelSubtitle,
                          onTap: () => context
                              .pushNamed(AppRouteNames.athleteSportsLevels),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          icon: Icons.emoji_events_outlined,
                          title: 'Conquistas',
                          subtitle: viewData.achievementsSubtitle,
                          variant: AthleteSettingsIconVariant.yellow,
                          trailingBadge: AthleteSettingsOrangeBadge(
                            label: viewData.achievementsTrailing,
                          ),
                          onTap: () => context
                              .pushNamed(AppRouteNames.athleteAchievements),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          icon: Icons.calendar_month_outlined,
                          title: 'Minhas reservas',
                          subtitle: viewData.bookingsSubtitle,
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () => openDiscoverAgendaTab(context, ref: ref),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          icon: Icons.emoji_events_rounded,
                          title: 'Histórico de partidas',
                          subtitle: matchHistorySubtitle,
                          onTap: () => context
                              .pushNamed(AppRouteNames.athleteMatchHistory),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          key: const Key('athlete-settings-evaluations'),
                          icon: Icons.insights_rounded,
                          title: 'Avaliações dos professores',
                          subtitle: 'Notas e comentários da sua evolução',
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () => context
                              .pushNamed(AppRouteNames.athleteEvaluations),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          key: const Key('athlete-settings-private-lessons'),
                          icon: Icons.event_available_outlined,
                          title: 'Aulas particulares',
                          subtitle: 'Agende com seus professores',
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () => context
                              .pushNamed(AppRouteNames.athletePrivateLessons),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          key: const Key('athlete-settings-lesson-plans'),
                          icon: Icons.edit_note_rounded,
                          title: 'Planos das aulas',
                          subtitle: 'O roteiro que o professor publicou',
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () => context
                              .pushNamed(AppRouteNames.athleteLessonPlans),
                          showDivider: false,
                        ),
                      ],
                    ),
                    SizedBox(height: AthleteSettingsTokens.sectionGap),
                    // Vínculos professor ↔ arena (Minhas arenas) — só com vínculo;
                    // traz o próprio espaçamento.
                    const ProfessorLinksSettingsGroup(),
                    const CenterCoachSettingsGroup(),
                    if (canSwitchRole) ...[
                      AthleteSettingsGroup(
                        sectionLabel: 'ACESSO',
                        children: [
                          AthleteSettingsTile(
                            icon: Icons.swap_horiz_rounded,
                            title: 'Trocar papel',
                            subtitle:
                                'Entrar como gestor, organizador ou atleta',
                            variant: AthleteSettingsIconVariant.orange,
                            onTap: () => navigateToRoleSelection(context, ref),
                            showDivider: false,
                          ),
                        ],
                      ),
                      SizedBox(height: AthleteSettingsTokens.sectionGap),
                    ],
                    AthleteSettingsGroup(
                      sectionLabel: 'PREFERÊNCIAS',
                      children: [
                        // TODO: Add back when implemented in the next version
                        // AthleteSettingsTile(
                        //   icon: Icons.notifications_outlined,
                        //   title: 'Notificações',
                        //   subtitle: viewData.notificationsSubtitle,
                        //   variant: AthleteSettingsIconVariant.neutral,
                        //   onTap: () => context.pushNamed(
                        //     AppRouteNames.athleteNotificationSettings,
                        //   ),
                        //   showDivider: true,
                        // ),
                        AthleteSettingsTile(
                          icon: Icons.visibility_outlined,
                          title: 'Privacidade e segurança',
                          subtitle: viewData.privacySubtitle,
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () => context
                              .pushNamed(AppRouteNames.athletePrivacySecurity),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          key: const Key('athlete-settings-appearance'),
                          icon: Icons.brightness_6_outlined,
                          title: 'Aparência',
                          subtitle: themePreference.label,
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () => showAthleteAppearanceSheet(context),
                          showDivider: true,
                        ),
                        const FocusAutoOpenSettingsTile(),
                        AthleteSettingsTile(
                          icon: Icons.language_rounded,
                          title: 'Idioma',
                          subtitle: 'Idioma do app',
                          variant: AthleteSettingsIconVariant.neutral,
                          trailing:
                              AthleteSettingsMutedTrailing(label: 'Português'),
                          showChevron: false,
                          onTap: () => showAthleteSettingsComingSoon(context),
                          showDivider: true,
                        ),
                        const CashbackSettingsTile(),
                        const WeatherCreditsSettingsTile(),
                        AthleteSettingsTile(
                          key: const Key('athlete-settings-billing'),
                          icon: Icons.receipt_long_outlined,
                          title: 'Cobranças',
                          subtitle: 'Tudo o que você paga',
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () =>
                              context.pushNamed(AppRouteNames.athleteBilling),
                          showDivider: false,
                        ),
                      ],
                    ),
                    SizedBox(height: AthleteSettingsTokens.sectionGap),
                    AthleteSettingsGroup(
                      sectionLabel: 'SOBRE',
                      children: [
                        const AppNewsSettingsTile(),
                        AthleteSettingsTile(
                          key: const Key('athlete-settings-blog'),
                          icon: Icons.article_outlined,
                          title: 'Blog',
                          subtitle:
                              'Notícias, dicas de treino e regras do jogo',
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () => context.pushNamed(AppRouteNames.blog),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          icon: Icons.help_outline_rounded,
                          title: 'Ajuda e suporte',
                          subtitle: 'Como usar cada função do app',
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: () =>
                              context.pushNamed(AppRouteNames.appGuide),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          icon: Icons.ios_share_rounded,
                          title: 'Convidar amigos',
                          subtitle: 'Compartilhe o NexaGO',
                          variant: AthleteSettingsIconVariant.neutral,
                          trailingBadge: const AthleteSettingsOrangeBadge(
                            label: '+50 XP',
                          ),
                          onTap: () =>
                              context.pushNamed(AppRouteNames.athleteReferral),
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          icon: Icons.shield_outlined,
                          title: 'Termos e privacidade',
                          subtitle: 'Documentos legais',
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: _openLegalSheet,
                          showDivider: false,
                        ),
                      ],
                    ),
                    SizedBox(height: AthleteSettingsTokens.sectionGap),
                    AthleteSettingsDangerGroup(
                      children: [
                        AthleteSettingsTile(
                          icon: Icons.logout_rounded,
                          title: 'Sair da conta',
                          subtitle: 'Encerrar sessão neste aparelho',
                          titleColor: context.themeColors.live,
                          iconColor: context.themeColors.live,
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: _signOut,
                          showDivider: true,
                        ),
                        AthleteSettingsTile(
                          icon: Icons.delete_outline_rounded,
                          title: 'Excluir conta',
                          subtitle: 'Apagar seus dados e a conta',
                          variant: AthleteSettingsIconVariant.neutral,
                          onTap: _deleteAccount,
                          showDivider: false,
                        ),
                      ],
                    ),
                    SizedBox(height: 28),
                    Center(
                      child: Text(
                        AthleteSettingsAppInfo.footerLabel,
                        style: AppTypography.mono(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: context.themeColors.onSurfaceMuted.withValues(
                            alpha: 0.75,
                          ),
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                )),
      ),
    );
  }

  PreferredSizeWidget _settingsAppBar(
    ThemeData theme, {
    required VoidCallback onBack,
  }) {
    return NexaAppBar(
      backgroundColor: context.themeColors.canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Center(
          child: Material(
            color: context.themeColors.surfaceRaised,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: context.themeColors.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
      title: Text(
        'Configurações',
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: context.themeColors.onSurface,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}
