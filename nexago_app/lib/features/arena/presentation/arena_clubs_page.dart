import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/app_currency_format.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import '../../../core/ui/fade_slide_in.dart';
import '../domain/arena_access_providers.dart';
import '../domain/arena_club.dart';
import '../domain/arena_club_admin_providers.dart';
import '../domain/arena_plan.dart';
import '../domain/arena_plan_providers.dart';
import '../domain/arena_schedule_providers.dart';
import '../domain/arena_staff_role.dart';
import 'plan/widgets/arena_plan_gate.dart';
import 'widgets/arena_async_state.dart';
import 'widgets/arena_dashboard_tokens.dart';

/// Clubinhos da arena gerida (jogo aberto com lista pública e PIX por sessão).
class ArenaClubsPage extends ConsumerWidget {
  const ArenaClubsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clubsAsync = ref.watch(managedArenaClubsProvider);
    final entitled = ref
        .watch(managedArenaCapabilitiesProvider)
        .contains(ArenaCapability.clubinho);
    final arenaName = ref.watch(managedArenaDetailProvider).valueOrNull?.name;
    // Achado da varredura: esta tela não está nos anchors do brief, mas só é
    // alcançável pelo atalho de `arena_bookings_page.dart` (já gated) ou por
    // navegação direta à rota `/arena/clubs` — liberada por LEITURA de agenda
    // (Task 6). Sem este gate, quem só lê chegaria aqui e ainda encontraria
    // o botão que cria clubinho.
    final canWrite = ref.watch(arenaCanWriteProvider(ArenaArea.agenda));

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabeçalho na mesma coluna da lista (tablet).
            NexaContentWidth(
              child: _ClubsHeader(
                arenaName: arenaName,
                onBack: () => context.pop(),
                onAdd:
                    canWrite ? () => _onAdd(context, entitled: entitled) : null,
              ),
            ),
            Expanded(
              child: clubsAsync.when(
                data: (clubs) {
                  if (!entitled && clubs.isEmpty) {
                    return const ArenaPlanUpsell(
                      capability: ArenaCapability.clubinho,
                    );
                  }
                  if (clubs.isEmpty) {
                    return const ArenaEmptyState(
                      title: 'Nenhum clubinho',
                      message:
                          'Crie um clubinho para abrir um jogo recorrente '
                          'com lista pública e pagamento PIX por sessão.',
                      icon: Icons.groups_rounded,
                    );
                  }
                  return NexaReadableInset(
                    builder: (_, inset) => ListView(
                      padding: EdgeInsets.fromLTRB(
                          ArenaDashboardTokens.horizontalPadding + inset,
                          16,
                          ArenaDashboardTokens.horizontalPadding + inset,
                          32),
                      children: [
                        if (!entitled) ...[
                          const ArenaPlanReadOnlyBanner(
                            message:
                                'O Clubinho faz parte dos planos Pro e Elite. '
                                'Assine para criar novos clubinhos.',
                          ),
                          const SizedBox(height: 12),
                        ],
                        for (var i = 0; i < clubs.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          FadeSlideIn(
                            duration: Duration(milliseconds: 320 + i * 40),
                            offsetY: 8,
                            child: _ClubCard(club: clubs[i]),
                          ),
                        ],
                      ],
                    ),
                  );
                },
                loading: () => const ArenaLoadingState(
                  label: 'Carregando clubinhos...',
                ),
                error: (e, _) => ArenaErrorState(message: '$e'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _onAdd(BuildContext context, {required bool entitled}) {
    if (!entitled) {
      showArenaPlanUpsellSheet(
        context,
        capability: ArenaCapability.clubinho,
      );
      return;
    }
    context.pushNamed(AppRouteNames.arenaClubNew);
  }
}

class _ClubsHeader extends StatelessWidget {
  const _ClubsHeader({
    required this.arenaName,
    required this.onBack,
    required this.onAdd,
  });

  final String? arenaName;
  final VoidCallback onBack;

  /// `null` esconde o botão "Novo" — quem só lê a agenda não cria clubinho.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = arenaName?.trim().isNotEmpty == true
        ? arenaName!.trim().toUpperCase()
        : 'ARENA';

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: context.themeColors.surfaceRaised,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onBack,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: context.themeColors.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GESTOR · $label',
                  style: AppTypography.mono(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Clubinho',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: context.themeColors.onSurface,
                    fontSize: 26,
                    height: 1.05,
                  ),
                ),
              ],
            ),
          ),
          if (onAdd != null) ...[
            const SizedBox(width: 8),
            Material(
              color: AppColors.brand,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onAdd,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.add_rounded,
                          color: AppColors.black,
                          size: 20,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Novo',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppColors.black,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClubCard extends StatelessWidget {
  const _ClubCard({required this.club});

  final ArenaClub club;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = club.isActive
        ? AppColors.win
        : club.isPaused
            ? AppColors.pending
            : context.themeColors.onSurfaceMuted;
    final courts = club.courtNames.isNotEmpty
        ? '${club.courtNames.length} '
            'quadra${club.courtNames.length == 1 ? '' : 's'}'
        : 'Sem quadras';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.pushNamed(
          AppRouteNames.arenaClubDetail,
          pathParameters: {'clubId': club.id},
        ),
        borderRadius: BorderRadius.circular(ArenaDashboardTokens.cardRadius),
        child: Ink(
          decoration: ArenaDashboardTokens.cardDecoration(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.brand.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.groups_rounded,
                    color: AppColors.brand,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              club.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: context.themeColors.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              club.statusLabel.toUpperCase(),
                              style: TextStyle(
                                color: context.themeColors
                                    .readableTone(statusColor),
                                fontWeight: FontWeight.w800,
                                fontSize: 9,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${club.recurrenceLabel} · $courts · '
                        '${club.capacity} vagas',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: context.themeColors.onSurfaceMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatBRL(club.priceReais),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: context.themeColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'por atleta',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: context.themeColors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.themeColors.onSurfaceMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
