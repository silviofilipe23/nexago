import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/location/location_permission_status.dart';
import '../../../../../core/location/user_location_providers.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/club_discovery_filters.dart';
import '../../../domain/club_discovery_providers.dart';
import '../../../domain/club_sessions_discovery_logic.dart';
import 'club_discovery_filters.dart';

/// Abre o painel de filtros. Devolve os filtros escolhidos, ou nulo se o
/// atleta fechar sem aplicar.
Future<ClubDiscoveryFilters?> showClubFiltersSheet(
  BuildContext context, {
  required List<ArenaClubSession> sessions,
  required String? dayKey,
  required ClubDiscoveryFilters filters,
}) {
  return showModalBottomSheet<ClubDiscoveryFilters>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.themeColors.surfaceSheet,
    builder: (_) => ClubFiltersSheet(
      sessions: sessions,
      dayKey: dayKey,
      initial: filters,
    ),
  );
}

/// Painel de filtros dos clubinhos: arena, distância, horário, preço, vagas
/// e pagamento na arena. O botão de baixo já diz quantos clubinhos sobram.
class ClubFiltersSheet extends ConsumerStatefulWidget {
  const ClubFiltersSheet({
    super.key,
    required this.sessions,
    required this.dayKey,
    required this.initial,
  });

  final List<ArenaClubSession> sessions;
  final String? dayKey;
  final ClubDiscoveryFilters initial;

  @override
  ConsumerState<ClubFiltersSheet> createState() => _ClubFiltersSheetState();
}

class _ClubFiltersSheetState extends ConsumerState<ClubFiltersSheet> {
  late ClubDiscoveryFilters _draft = widget.initial;
  bool _locating = false;

  void _set(ClubDiscoveryFilters next) => setState(() => _draft = next);

  /// O pedido de permissão nasce aqui, do toque do atleta — nunca do provider.
  Future<void> _useMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final service = ref.read(userLocationServiceProvider);
      final status = await service.ensurePermission();
      if (!mounted) return;
      switch (status) {
        case LocationPermissionStatus.granted:
          ref.invalidate(userLocationProvider);
          await ref.read(userLocationProvider.future);
        case LocationPermissionStatus.deniedForever:
          await service.openSettings(app: true);
        case LocationPermissionStatus.serviceDisabled:
          await service.openSettings(app: false);
        case LocationPermissionStatus.denied:
          break;
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final distances = ref.watch(clubArenaDistancesProvider);
    final arenas = clubSessionArenas(widget.sessions);
    final count = filterClubSessions(
      widget.sessions,
      dayKey: widget.dayKey,
      filters: _draft,
      distancesKm: distances,
    ).length;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filtros',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('clubs-sheet-clear'),
                    onPressed: _draft.isEmpty
                        ? null
                        : () => _set(ClubDiscoveryFilters.none),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.brandText,
                    ),
                    child: const Text('Limpar'),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (arenas.length > 1)
                      _Section(
                        title: 'Arena',
                        children: [
                          _choice('arena-all', 'Todas', _draft.arenaId == null,
                              () => _set(_draft.withArena(null))),
                          for (final a in arenas)
                            _choice(
                                'arena-${a.id}',
                                a.name,
                                _draft.arenaId == a.id,
                                () => _set(_draft.withArena(a.id))),
                        ],
                      ),
                    _Section(
                      title: 'Distância',
                      note: distances == null
                          ? _LocationNote(
                              locating: _locating,
                              onUseLocation: _useMyLocation,
                            )
                          : null,
                      children: [
                        _choice('km-any', 'Qualquer', _draft.maxKm == null,
                            () => _set(_draft.withMaxKm(null))),
                        for (final km in clubDistanceOptionsKm)
                          _choice(
                            'km-${km.toInt()}',
                            clubDistanceLabel(km),
                            _draft.maxKm == km,
                            distances == null
                                ? null
                                : () => _set(_draft.withMaxKm(km)),
                          ),
                      ],
                    ),
                    _Section(
                      title: 'Horário',
                      caption: 'Pelo horário de início: '
                          '${ClubDayPeriod.values.map((p) => '${p.label.toLowerCase()} ${p.hint}').join(', ')}.',
                      children: [
                        _choice('period-any', 'Qualquer', _draft.period == null,
                            () => _set(_draft.withPeriod(null))),
                        for (final p in ClubDayPeriod.values)
                          _choice(
                              'period-${p.name}',
                              p.label,
                              _draft.period == p,
                              () => _set(_draft.withPeriod(p))),
                      ],
                    ),
                    _Section(
                      title: 'Preço por atleta',
                      children: [
                        _choice(
                            'price-any',
                            'Qualquer',
                            _draft.maxPriceReais == null,
                            () => _set(_draft.withMaxPrice(null))),
                        for (final reais in clubPriceOptionsReais)
                          _choice(
                            'price-${reais.toInt()}',
                            clubPriceCapLabel(reais),
                            _draft.maxPriceReais == reais,
                            () => _set(_draft.withMaxPrice(reais)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _Toggle(
                      keyName: 'spots',
                      title: 'Só com vagas',
                      subtitle: 'Esconde as listas cheias',
                      value: _draft.onlyWithSpots,
                      onChanged: (v) => _set(_draft.withOnlyWithSpots(v)),
                    ),
                    _Toggle(
                      keyName: 'onsite',
                      title: 'Pagar na arena',
                      subtitle: 'Garante a vaga sem PIX antecipado',
                      value: _draft.payAtArena,
                      onChanged: (v) => _set(_draft.withPayAtArena(v)),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton(
                key: const Key('clubs-sheet-apply'),
                onPressed: () => Navigator.of(context).pop(_draft),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.brand,
                  foregroundColor: AppColors.black,
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  count == 0
                      ? 'Nenhum clubinho com esses filtros'
                      : count == 1
                          ? 'Ver 1 clubinho'
                          : 'Ver $count clubinhos',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(
    String id,
    String label,
    bool selected,
    VoidCallback? onTap,
  ) =>
      ClubFilterChip(
        key: Key('clubs-sheet-$id'),
        label: label,
        selected: selected,
        onTap: onTap,
      );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.children,
    this.caption,
    this.note,
  });

  final String title;
  final String? caption;
  final Widget? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(
              caption!,
              style: TextStyle(fontSize: 12.5, color: colors.onSurfaceMuted),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: children),
          if (note != null) ...[const SizedBox(height: 8), note!],
        ],
      ),
    );
  }
}

class _LocationNote extends StatelessWidget {
  const _LocationNote({required this.locating, required this.onUseLocation});

  final bool locating;
  final VoidCallback onUseLocation;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.near_me_outlined,
              size: 16,
              color: colors.onSurfaceMuted,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Precisamos da sua localização para medir a distância.',
                style: TextStyle(fontSize: 12.5, color: colors.onSurfaceMuted),
              ),
            ),
          ],
        ),
        TextButton(
          key: const Key('clubs-sheet-use-location'),
          onPressed: locating ? null : onUseLocation,
          style: TextButton.styleFrom(
            foregroundColor: colors.brandText,
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          child: locating
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Usar minha localização'),
        ),
      ],
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.keyName,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String keyName;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SwitchListTile.adaptive(
      key: Key('clubs-sheet-$keyName'),
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      activeTrackColor: AppColors.brand,
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12.5, color: colors.onSurfaceMuted),
      ),
    );
  }
}
