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
import '../domain/club_sessions_discovery_logic.dart';
import 'widgets/club_discovery/club_discovery_card.dart';
import 'widgets/club_discovery/club_discovery_filters.dart';

/// A partir daqui os clubinhos vão em grade de 2 colunas (tablet).
const double _wideMinWidth = 600;

/// Clubinhos abertos de todas as arenas (`/clubinhos`): a porta Clubinho da
/// aba Jogar. Filtra por dia e por arena; cada card abre a sessão, onde o
/// atleta entra na lista.
class ClubSessionsDiscoveryPage extends ConsumerStatefulWidget {
  const ClubSessionsDiscoveryPage({super.key});

  @override
  ConsumerState<ClubSessionsDiscoveryPage> createState() =>
      _ClubSessionsDiscoveryPageState();
}

class _ClubSessionsDiscoveryPageState
    extends ConsumerState<ClubSessionsDiscoveryPage> {
  String? _dayKey;
  String? _arenaId;

  void _clearFilters() => setState(() {
        _dayKey = null;
        _arenaId = null;
      });

  Future<void> _pickArena(List<({String id, String name})> arenas) async {
    final picked = await showClubArenaFilterSheet(
      context,
      arenas: arenas,
      selectedArenaId: _arenaId,
    );
    if (!mounted || picked == null) return;
    setState(() => _arenaId = picked.arenaId);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(openClubSessionsProvider);
    final sessions = async.valueOrNull ?? const <ArenaClubSession>[];
    final arenas = clubSessionArenas(sessions);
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
                      arenaFilterActive: _arenaId != null,
                      onFilterArenas:
                          arenas.length > 1 ? () => _pickArena(arenas) : null,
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
                              arenaId: _arenaId,
                              onDay: (key) => setState(() => _dayKey = key),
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
    required this.arenaId,
    required this.onDay,
    required this.onClear,
  });

  final List<ArenaClubSession> sessions;
  final bool wide;
  final EdgeInsets padding;
  final String? dayKey;
  final String? arenaId;
  final ValueChanged<String?> onDay;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final days = buildClubDayOptions(sessions, now: now);
    // Dia que sumiu da lista (a sessão lotou ou passou) volta para "Todos".
    final day = days.any((d) => d.dayKey == dayKey) ? dayKey : null;
    final visible = filterClubSessions(sessions, dayKey: day, arenaId: arenaId);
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
