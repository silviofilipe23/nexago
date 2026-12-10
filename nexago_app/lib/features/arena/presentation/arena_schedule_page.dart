import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/fade_slide_in.dart';
import '../domain/arena_access_providers.dart';
import '../domain/arena_providers.dart';
import '../domain/arena_schedule_models.dart';
import '../domain/arena_shell_providers.dart';
import '../domain/arena_slot_detail_args.dart';
import '../domain/arena_staff_role.dart';
import 'widgets/arena_async_state.dart';
import 'widgets/arena_dashboard_tokens.dart';
import 'widgets/arena_schedule_block_sheet.dart';
import 'widgets/arena_schedule_date_picker_sheet.dart';
import 'widgets/arena_schedule_day_strip.dart';
import 'widgets/arena_schedule_filters.dart';
import 'widgets/arena_schedule_header.dart';
import 'widgets/arena_schedule_hour_group.dart';

class ArenaSchedulePage extends ConsumerWidget {
  const ArenaSchedulePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final managedArena = ref.watch(managedArenaIdProvider);
    final groupsAsync = ref.watch(arenaScheduleGroupedSlotsProvider);

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: managedArena.when(
          data: (arenaId) {
            if (arenaId == null || arenaId.isEmpty) {
              return const ArenaEmptyState(
                title: 'Arena não encontrada',
                message: 'Nenhuma arena vinculada ao seu usuário como gestor.',
                icon: Icons.store_mall_directory_outlined,
              );
            }
            return CustomScrollView(
              controller:
                  ref.watch(arenaShellScrollRegistryProvider).controllerFor(1),
              physics: ArenaDashboardTokens.shellScrollPhysics,
              slivers: [
                SliverNexaContentWidth(
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            ArenaDashboardTokens.horizontalPadding,
                            12,
                            ArenaDashboardTokens.horizontalPadding,
                            0,
                          ),
                          child: FadeSlideIn(
                            child: ArenaScheduleHeader(
                              onOpenCalendar: () => _openCalendar(context, ref),
                            ),
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 16)),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ArenaDashboardTokens.horizontalPadding,
                          ),
                          child: ArenaScheduleDayStrip(),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 16)),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ArenaDashboardTokens.horizontalPadding,
                          ),
                          child: ArenaScheduleFilters(),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 12)),
                      ..._scheduleGroupsSlivers(
                        context: context,
                        ref: ref,
                        arenaId: arenaId,
                        groupsAsync: groupsAsync,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
          loading: () => const ArenaLoadingState(label: 'Carregando arena...'),
          error: (e, _) => ArenaErrorState(message: '$e'),
        ),
      ),
    );
  }

  List<Widget> _scheduleGroupsSlivers({
    required BuildContext context,
    required WidgetRef ref,
    required String arenaId,
    required AsyncValue<List<ArenaScheduleHourGroup>> groupsAsync,
  }) {
    if (groupsAsync.isLoading && !groupsAsync.hasValue) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: ArenaLoadingState(label: 'Buscando horários...'),
        ),
      ];
    }
    if (groupsAsync.hasError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ArenaErrorState(
            message: 'Erro ao carregar horários.\n${groupsAsync.error}',
          ),
        ),
      ];
    }

    final groups = groupsAsync.value ?? const [];
    if (groups.isEmpty) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: ArenaEmptyState(
            title: 'Agenda vazia',
            message: 'Nenhum horário neste dia para os filtros atuais.',
            icon: Icons.event_busy_outlined,
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
          ArenaDashboardTokens.horizontalPadding,
          4,
          ArenaDashboardTokens.horizontalPadding,
          ArenaDashboardTokens.shellScrollBottomPadding(context),
        ),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final group = groups[index];
              return FadeSlideIn(
                duration: Duration(milliseconds: 380 + index * 40),
                offsetY: 10,
                child: ArenaScheduleHourGroupSection(
                  group: group,
                  onSlotTap: (row) => _openSlotDetail(context, row: row),
                  onSlotLongPress: (row) => _openBlockSheet(
                    context,
                    ref,
                    arenaId: arenaId,
                    row: row,
                  ),
                ),
              );
            },
            childCount: groups.length,
          ),
        ),
      ),
    ];
  }

  Future<void> _openCalendar(BuildContext context, WidgetRef ref) async {
    final picked = await ArenaScheduleDatePickerSheet.show(context);
    if (picked != null) {
      ref.read(arenaScheduleSelectedDateProvider.notifier).state =
          arenaDateOnly(picked);
    }
  }

  void _openSlotDetail(
    BuildContext context, {
    required ArenaScheduleCourtRow row,
  }) {
    context.pushNamed(
      AppRouteNames.arenaSlotDetail,
      pathParameters: {'slotId': row.slot.id},
      extra: ArenaSlotDetailArgs(slot: row.slot, courtName: row.courtName),
    );
  }

  Future<void> _openBlockSheet(
    BuildContext context,
    WidgetRef ref, {
    required String arenaId,
    required ArenaScheduleCourtRow row,
  }) async {
    // Manutenção lê a agenda mas não escreve — bloquear grava. Mesmo idioma
    // já usado aqui pra gesto indisponível: early-return silencioso (igual
    // ao `!row.slot.isAvailable` logo abaixo), não desabilitar o long-press.
    final canWrite = ref.read(arenaCanWriteProvider(ArenaArea.agenda));
    if (!canWrite) return;
    if (!row.slot.isAvailable) return;
    final ok = await ArenaScheduleBlockSheet.show(
      context,
      slot: row.slot,
      courtName: row.courtName,
    );
    if (ok && context.mounted) {
      showAppSnackBar(context, 'Horário bloqueado.');
    }
  }
}
