import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../../../core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/text/safe_display_text.dart';
import '../../../../arenas/domain/arena_detail_agenda_labels.dart';
import '../../../../arenas/domain/arena_list_item.dart';
import '../../../../arenas/domain/arena_search_filter_logic.dart';
import '../../../../arenas/domain/arena_search_filters.dart';
import '../../../../arenas/domain/arena_slot.dart';
import '../../../../arenas/domain/nearby_arenas_logic.dart';
import '../../../../arenas/domain/slots_page_logic.dart';
import 'arena_search_highlight.dart';
import 'arena_search_sport_chips.dart';

class ArenaSearchArenaCard extends StatelessWidget {
  const ArenaSearchArenaCard({
    super.key,
    required this.item,
    required this.searchQuery,
    required this.isFavorite,
    required this.isFavoritePending,
    required this.isBestPrice,
    required this.selectedSportChip,
    required this.onOpenArena,
    required this.onToggleFavorite,
    required this.onReserveSlot,
  });

  final FilteredArenaSearchResult item;
  final String searchQuery;
  final bool isFavorite;
  final bool isFavoritePending;
  final bool isBestPrice;
  final ArenaSportChip selectedSportChip;
  final VoidCallback onOpenArena;
  final VoidCallback? onToggleFavorite;

  /// Toque num horário do card: reserva aquele horário direto. `null` deixa
  /// os horários só de leitura.
  final ValueChanged<ArenaSlot>? onReserveSlot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = item.result;
    final arena = result.arena;
    final place = arenaPlaceFields(arena);
    final location = sanitizeUtf16(
      '${place.city}${place.state.isNotEmpty ? ', ${place.state}' : ''}',
    );
    final courts = result.availableCourtsCount;
    final courtsLabel = courts == 1 ? '1 QUADRA' : '$courts QUADRAS';
    final kmLabel = item.kmDistance != null
        ? '${item.kmDistance!.toStringAsFixed(1)} km'
        : '—';
    final priceValue = formatBRLWhole(result.displayPricePerHourReais);
    final rating = arena.ratingAverage > 0
        ? arena.ratingAverage.toStringAsFixed(1)
        : '—';
    final reviews = arena.reviewsCount;
    final score = arena.reputationScore;
    final slot = result.selectedSlot;
    // Resultado montado fora da busca (sem a lista do card) ainda mostra o
    // horário escolhido.
    final slots = result.cardSlots.isNotEmpty
        ? result.cardSlots
        : [if (slot != null) slot];

    return Material(
      color: context.themeColors.surfaceCard,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenArena,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeroImage(
              arena: arena,
              courtsLabel: courtsLabel,
              kmLabel: kmLabel,
              isFavorite: isFavorite,
              isFavoritePending: isFavoritePending,
              isBestPrice: isBestPrice && result.hasAvailability,
              onToggleFavorite: onToggleFavorite,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              buildArenaSearchHighlightedName(
                                context,
                                arena.name,
                                searchQuery,
                                baseStyle: theme.textTheme.titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      color: context.themeColors.onSurface,
                                    ),
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              location,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: context.themeColors.onSurfaceMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 16,
                                  color: AppColors.pending,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  rating,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: context.themeColors.onSurface,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  reviews > 0 ? '($reviews av.)' : '(sem av.)',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: context.themeColors.onSurfaceMuted,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Icon(
                                  Icons.emoji_events_outlined,
                                  size: 16,
                                  color: context.themeColors.brandText,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Score',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: context.themeColors.onSurface,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  '$score',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    color: context.themeColors.brandText,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'A PARTIR DE',
                            style: AppTypography.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: context.themeColors.onSurfaceMuted,
                            ),
                          ),
                          SizedBox(height: 2),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                priceValue,
                                style: AppTypography.mono(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 22,
                                  color: context.themeColors.onSurface,
                                  height: 1,
                                ),
                              ),
                              Text(
                                '/h',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: context.themeColors.onSurfaceMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  _CardSlots(
                    slots: slots,
                    highlightedStart: slot?.startTime,
                    sportChip: selectedSportChip,
                    onReserveSlot: onReserveSlot,
                  ),
                ],
              ),
            ),
            _ViewArenaRow(onTap: onOpenArena),
          ],
        ),
      ),
    );
  }
}

/// Horários do dia para reservar direto do card. O primeiro, o mais perto do
/// que o atleta pediu, vem destacado.
class _CardSlots extends StatelessWidget {
  const _CardSlots({
    required this.slots,
    required this.highlightedStart,
    required this.sportChip,
    required this.onReserveSlot,
  });

  static const double chipHeight = 44;
  static const double gap = 8;

  final List<ArenaSlot> slots;
  final String? highlightedStart;
  final ArenaSportChip sportChip;
  final ValueChanged<ArenaSlot>? onReserveSlot;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final muted = AppTypography.mono(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
      color: colors.onSurfaceMuted,
    );
    if (slots.isEmpty) {
      return Row(
        children: [
          Icon(Icons.event_busy_rounded, size: 16, color: colors.onSurfaceMuted),
          const SizedBox(width: 6),
          Text(
            'Sem horário livre neste dia',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceMuted,
                ),
          ),
        ],
      );
    }
    final day = agendaSelectionDayLabel(
      slotDayOnly(slots.first.date),
      slotDayOnly(DateTime.now()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              arenaSearchSportChipIcon(sportChip),
              size: 14,
              color: colors.brandText,
            ),
            const SizedBox(width: 6),
            Text('RESERVAR ${day.toUpperCase()}', style: muted),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: chipHeight,
          child: ListView.separated(
            key: const Key('arena-card-slots'),
            scrollDirection: Axis.horizontal,
            itemCount: slots.length,
            separatorBuilder: (_, _) => const SizedBox(width: gap),
            itemBuilder: (context, i) {
              final slot = slots[i];
              final onReserve = onReserveSlot;
              return _SlotChip(
                label: slot.startTime,
                highlighted: slot.startTime == highlightedStart,
                onTap: onReserve == null ? null : () => onReserve(slot),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.label,
    required this.highlighted,
    required this.onTap,
  });

  static const double minWidth = 66;

  final String label;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      label: 'Reservar às $label',
      excludeSemantics: true,
      child: Material(
        color: colors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: highlighted
              ? const BorderSide(color: AppColors.brand, width: 1.5)
              : BorderSide(color: colors.outline.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: minWidth),
            child: Center(
              widthFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  label,
                  style: AppTypography.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: highlighted ? colors.brandText : colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rodapé do card: deixa claro que existe a página da arena e o que tem nela.
class _ViewArenaRow extends StatelessWidget {
  const _ViewArenaRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: 'Ver arena: fotos, estrutura e avaliações',
      excludeSemantics: true,
      child: InkWell(
        key: const Key('arena-card-view-arena'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colors.outline.withValues(alpha: 0.3)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Ver arena',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      'Fotos, estrutura e avaliações',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 26,
                  color: colors.brandText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroImage extends StatelessWidget {
  const _HeroImage({
    required this.arena,
    required this.courtsLabel,
    required this.kmLabel,
    required this.isFavorite,
    required this.isFavoritePending,
    required this.isBestPrice,
    required this.onToggleFavorite,
  });

  final ArenaListItem arena;
  final String courtsLabel;
  final String kmLabel;
  final bool isFavorite;
  final bool isFavoritePending;
  final bool isBestPrice;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final cover = arena.coverUrl;
    final hasCover = cover != null && cover.isNotEmpty;

    return SizedBox(
      height: 140,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasCover)
            CachedNetworkImage(imageUrl: cover, fit: BoxFit.cover)
          else
            ColoredBox(color: arenaSearchTintColor(arena.id)),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.05),
                  Colors.black.withValues(alpha: 0.45),
                ],
              ),
            ),
          ),
          Positioned(left: 10, top: 10, child: _Pill(label: courtsLabel)),
          Positioned(
            right: 10,
            top: 10,
            child: Row(
              children: [
                _Pill(label: kmLabel),
                SizedBox(width: 8),
                _FavoriteIcon(
                  isFavorite: isFavorite,
                  isPending: isFavoritePending,
                  onTap: onToggleFavorite,
                ),
              ],
            ),
          ),
          if (isBestPrice)
            Positioned(
              left: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt_rounded, size: 14, color: AppColors.black),
                    SizedBox(width: 4),
                    Text(
                      'MELHOR PREÇO',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                        color: AppColors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: AppTypography.mono(
          color: AppColors.white,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _FavoriteIcon extends StatelessWidget {
  const _FavoriteIcon({
    required this.isFavorite,
    required this.isPending,
    required this.onTap,
  });

  final bool isFavorite;
  final bool isPending;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: isPending
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                )
              : Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: isFavorite ? const Color(0xFFE53935) : AppColors.white,
                  size: 20,
                ),
        ),
      ),
    );
  }
}
