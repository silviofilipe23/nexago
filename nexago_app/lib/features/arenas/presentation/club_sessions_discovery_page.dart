import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/ui/app_status_views.dart';
import '../../athlete/domain/athlete_profile_providers.dart';
import '../domain/arena_club_providers.dart';
import '../domain/arena_club_session.dart';
import '../domain/arenas_providers.dart';
import '../domain/club_discovery_filters.dart';
import '../domain/club_discovery_providers.dart';
import '../domain/club_sessions_discovery_logic.dart';
import 'widgets/club_discovery/club_discovery_card.dart';
import 'widgets/club_discovery/club_discovery_filters.dart';
import 'widgets/club_discovery/club_discovery_filters_sheet.dart';

/// A partir daqui os clubinhos vão em grade de 2 colunas (tablet).
const double _wideMinWidth = 600;

/// Clubinhos abertos de todas as arenas (`/clubinhos`): a porta Clubinho da
/// aba Jogar. Filtra por dia e, no painel de filtros, por arena, distância,
/// horário, preço, vagas e pagamento na arena; cada card abre a sessão, onde
/// o atleta entra na lista.
class ClubSessionsDiscoveryPage extends ConsumerStatefulWidget {
  const ClubSessionsDiscoveryPage({super.key});

  @override
  ConsumerState<ClubSessionsDiscoveryPage> createState() =>
      _ClubSessionsDiscoveryPageState();
}

class _ClubSessionsDiscoveryPageState
    extends ConsumerState<ClubSessionsDiscoveryPage> {
  String? _dayKey;
  ClubDiscoveryFilters _filters = ClubDiscoveryFilters.none;

  void _clearFilters() => setState(() {
        _dayKey = null;
        _filters = ClubDiscoveryFilters.none;
      });

  Future<void> _openFilters(List<ArenaClubSession> sessions) async {
    final picked = await showClubFiltersSheet(
      context,
      sessions: sessions,
      dayKey: _dayKey,
      filters: _filters,
    );
    if (!mounted || picked == null) return;
    setState(() => _filters = picked);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(openClubSessionsProvider);
    final sessions = async.valueOrNull ?? const <ArenaClubSession>[];
    final city =
        ref.watch(athleteProfileProvider).valueOrNull?.city.trim() ?? '';

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: NexaReadableInset(
          builder: (_, inset) => LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth - inset * 2 >= _wideMinWidth;
              final pad = wide ? AppSpacing.xl : AppSpacing.lg;
              final hPad = EdgeInsets.symmetric(horizontal: pad + inset);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: hPad.copyWith(top: pad, bottom: AppSpacing.lg),
                    child: ClubDiscoveryHeader(
                      city: city,
                      wide: wide,
                      activeFilters: _filters.activeCount,
                      onOpenFilters: sessions.isEmpty
                          ? null
                          : () => _openFilters(sessions),
                    ),
                  ),
                  Expanded(
                    child: async.when(
                      loading: () =>
                          const AppLoadingView(message: 'Buscando clubinhos…'),
                      error: (e, _) => AppErrorView(
                        title: 'Não foi possível carregar',
                        message: friendlyErrorMessage(
                          e,
                          action: 'Não foi possível carregar os clubinhos',
                          logReason: 'clubinhos:carregar',
                        ),
                        onRetry: () => ref.invalidate(openClubSessionsProvider),
                      ),
                      data: (_) => sessions.isEmpty
                          ? const AppEmptyView(
                              icon: Icons.groups_outlined,
                              title: 'Nenhum clubinho aberto',
                              subtitle:
                                  'Quando uma arena abrir um jogo aberto, '
                                  'ele aparece aqui para você entrar na lista.',
                            )
                          : _ClubList(
                              sessions: sessions,
                              wide: wide,
                              padding: hPad,
                              dayKey: _dayKey,
                              filters: _filters,
                              onDay: (key) => setState(() => _dayKey = key),
                              onFilters: (next) =>
                                  setState(() => _filters = next),
                              onClear: _clearFilters,
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ClubList extends ConsumerWidget {
  const _ClubList({
    required this.sessions,
    required this.wide,
    required this.padding,
    required this.dayKey,
    required this.filters,
    required this.onDay,
    required this.onFilters,
    required this.onClear,
  });

  final List<ArenaClubSession> sessions;
  final bool wide;
  final EdgeInsets padding;
  final String? dayKey;
  final ClubDiscoveryFilters filters;
  final ValueChanged<String?> onDay;
  final ValueChanged<ClubDiscoveryFilters> onFilters;
  final VoidCallback onClear;

  /// As pílulas dos filtros ligados, cada uma desligando o seu.
  List<ClubActiveFilter> _activeFilters() {
    final arenaId = filters.arenaId;
    final km = filters.maxKm;
    final period = filters.period;
    final price = filters.maxPriceReais;
    String arenaName(String id) => sessions
        .firstWhere(
          (s) => s.arenaId == id,
          orElse: () => sessions.first,
        )
        .arenaName;
    return [
      if (arenaId != null)
        ClubActiveFilter(
          id: 'arena',
          label: arenaName(arenaId),
          onClear: () => onFilters(filters.withArena(null)),
        ),
      if (km != null)
        ClubActiveFilter(
          id: 'km',
          label: clubDistanceLabel(km),
          onClear: () => onFilters(filters.withMaxKm(null)),
        ),
      if (period != null)
        ClubActiveFilter(
          id: 'period',
          label: period.label,
          onClear: () => onFilters(filters.withPeriod(null)),
        ),
      if (price != null)
        ClubActiveFilter(
          id: 'price',
          label: clubPriceCapLabel(price),
          onClear: () => onFilters(filters.withMaxPrice(null)),
        ),
      if (filters.onlyWithSpots)
        ClubActiveFilter(
          id: 'spots',
          label: 'Com vagas',
          onClear: () => onFilters(filters.withOnlyWithSpots(false)),
        ),
      if (filters.payAtArena)
        ClubActiveFilter(
          id: 'onsite',
          label: 'Pagar na arena',
          onClear: () => onFilters(filters.withPayAtArena(false)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final days = buildClubDayOptions(sessions, now: now);
    // Dia que sumiu da lista (a sessão lotou ou passou) volta para "Todos".
    final day = days.any((d) => d.dayKey == dayKey) ? dayKey : null;
    final visible = filterClubSessions(
      sessions,
      dayKey: day,
      filters: filters,
      distancesKm: ref.watch(clubArenaDistancesProvider),
    );
    final covers = {
      for (final a
          in ref.watch(partnerArenasStreamProvider).valueOrNull ?? const [])
        a.id: a.coverUrl,
    };
    final joined = activeClubSessionIds(
      ref.watch(myClubParticipationsProvider).valueOrNull ?? const [],
    );

    Widget card(ArenaClubSession s) => ClubDiscoveryCard(
          session: s,
          now: now,
          coverUrl: covers[s.arenaId],
          joined: joined.contains(s.id),
          roomy: wide,
        );

    return ListView(
      padding: padding.copyWith(bottom: AppSpacing.xxxl),
      children: [
        ClubDayFilterBar(
          days: days,
          selectedDayKey: day,
          wide: wide,
          countLabel: clubSessionsCountLabel(visible.length),
          onSelected: onDay,
        ),
        if (!filters.isEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          ClubActiveFiltersRow(
            filters: _activeFilters(),
            onClearAll: () => onFilters(ClubDiscoveryFilters.none),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (visible.isEmpty)
          _NoMatch(onClear: onClear)
        else if (wide)
          for (var i = 0; i < visible.length; i += 2) ...[
            if (i > 0) const SizedBox(height: AppSpacing.lg),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: card(visible[i])),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: i + 1 < visible.length
                        ? card(visible[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ]
        else
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            card(visible[i]),
          ],
      ],
    );
  }
}

class _NoMatch extends StatelessWidget {
  const _NoMatch({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Column(
        children: [
          Icon(Icons.event_busy_outlined,
              size: 32, color: colors.onSurfaceMuted),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Nenhum clubinho com esse filtro',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            key: const Key('clubs-clear-filters'),
            onPressed: onClear,
            child: const Text('Ver todos os clubinhos'),
          ),
        ],
      ),
    );
  }
}
