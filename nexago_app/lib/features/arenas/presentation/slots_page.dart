import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_scaffold.dart';
import '../../../core/router/routes.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/fade_slide_in.dart';
import '../domain/arena_list_item.dart';
import '../domain/arenas_providers.dart';
import '../domain/capacity_slots_logic.dart';
import 'capacity_slots_view.dart';
import 'court_slots_view.dart';

/// Seleção de horários da arena: por horário (a arena define a quadra) ou com escolha de
/// quadra, conforme a distribuição da arena.
class SlotsPage extends ConsumerWidget {
  const SlotsPage({
    super.key,
    required this.arenaId,
    this.initialArena,
    this.initialDate,
    this.initialCourtId,
    this.initialStartTime,
    this.forceCourtChoice = false,
    this.initialSport,
  });

  final String arenaId;
  final ArenaListItem? initialArena;
  final DateTime? initialDate;
  final String? initialCourtId;
  final String? initialStartTime;

  /// Modo misto: o atleta tocou "Prefiro escolher a quadra" na grade por horário.
  final bool forceCourtChoice;

  /// Grade por horário: esporte já escolhido (código do catálogo).
  final String? initialSport;

  Widget _view(BuildContext context, ArenaListItem arena) {
    final allocation = arena.bookingAllocation;
    if (useCapacityGrid(allocation, initialCourtId: initialCourtId, forceCourtChoice: forceCourtChoice)) {
      return CapacitySlotsView(
        arena: arena,
        initialDate: initialDate,
        initialSport: initialSport,
        onChooseCourt: allocation.allowCourtChoice
            ? () => context.pushNamed(
                  AppRouteNames.arenaSlots,
                  pathParameters: {'arenaId': arena.id},
                  queryParameters: {'escolher': 'quadra'},
                  extra: arena,
                )
            : null,
      );
    }
    return CourtSlotsView(
      arena: arena,
      initialDate: initialDate,
      initialCourtId: initialCourtId,
      initialStartTime: initialStartTime,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncArena = ref.watch(arenaByIdProvider(arenaId));

    return asyncArena.when(
      data: (remote) {
        final arena = remote ?? initialArena;
        if (arena == null) {
          return AppScaffold(
            title: 'Horários',
            body: AppEmptyView(
              icon: Icons.event_busy_rounded,
              title: 'Arena não encontrada',
              subtitle: 'Volte e escolha uma arena na lista.',
              actionLabel: 'Voltar',
              onAction: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppRoutes.discover);
                }
              },
            ),
          );
        }
        return FadeSlideIn(child: _view(context, arena));
      },
      loading: () {
        if (initialArena != null) {
          return FadeSlideIn(child: _view(context, initialArena!));
        }
        return AppScaffold(
          title: 'Horários',
          body: const AppLoadingView(message: 'Carregando arena…'),
        );
      },
      error: (e, _) => AppScaffold(
        title: 'Horários',
        body: AppErrorView(
          title: 'Algo deu errado',
          message: e.toString().replaceFirst('Exception: ', ''),
          onRetry: () => ref.invalidate(arenaByIdProvider(arenaId)),
        ),
      ),
    );
  }
}
