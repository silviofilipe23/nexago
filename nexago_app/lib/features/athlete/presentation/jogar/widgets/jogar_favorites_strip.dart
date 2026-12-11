import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../arenas/domain/arena_list_item.dart';
import '../../../../arenas/presentation/arena_booking_navigation.dart';
import '../../../domain/favorites_providers.dart';

/// Quantas favoritas viram atalho na faixa; o resto fica na lista completa.
/// No celular os atalhos dividem a linha, então cabem dois.
const int jogarFavoritesMaxChips = 3;
const int _phoneMaxChips = 2;

/// Faixa "Arenas favoritas" no fim do hub: atalho para reservar de novo em
/// uma arena salva. Sem favoritas, explica como salvar. O cabeçalho abre a
/// lista completa.
class JogarFavoritesStrip extends ConsumerWidget {
  const JogarFavoritesStrip({
    super.key,
    required this.onOpenAll,
    this.wide = false,
  });

  final VoidCallback onOpenAll;

  /// Tablet: cabeçalho e atalhos na mesma linha.
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final arenas = ref.watch(favoriteArenasProvider).valueOrNull ?? const [];
    final shown =
        arenas.take(wide ? jogarFavoritesMaxChips : _phoneMaxChips).toList();
    final header = _Header(
      subtitle: arenas.isEmpty
          ? 'Toque no coração de uma arena para salvar aqui'
          : 'Reserve de novo em um toque',
      onTap: onOpenAll,
    );
    final chips = shown.isEmpty ? null : _Chips(arenas: shown, fill: !wide);

    return Material(
      key: const Key('jogar-favorites'),
      color: colors.surfaceCard,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.xlAll,
        side: AppBorders.baseSide(colors),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: wide && chips != null
            ? Row(
                children: [
                  Expanded(child: header),
                  const SizedBox(width: 16),
                  Flexible(child: chips),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  if (chips != null) ...[const SizedBox(height: 10), chips],
                ],
              ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.subtitle, required this.onTap});

  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final accent = colors.brandText;
    return InkWell(
      key: const Key('jogar-favorites-all'),
      onTap: onTap,
      borderRadius: AppRadii.mdAll,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              borderRadius: AppRadii.mdAll,
            ),
            child: Icon(Icons.favorite_rounded, size: 18, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Arenas favoritas',
                  style: AppTypography.titleS.copyWith(
                    fontSize: 16,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyS.copyWith(
                    fontSize: 13,
                    height: 1.35,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: colors.onSurfaceMuted,
          ),
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.arenas, required this.fill});

  final List<ArenaListItem> arenas;

  /// Celular: os atalhos dividem a largura em partes iguais.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    if (fill) {
      return Row(
        children: [
          for (var i = 0; i < arenas.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _chip(context, arenas[i])),
          ],
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final arena in arenas) _chip(context, arena)],
    );
  }

  Widget _chip(BuildContext context, ArenaListItem arena) {
    final colors = context.themeColors;
    return ActionChip(
      key: Key('jogar-favorite-${arena.id}'),
      onPressed: () => openArenaDetail(context, arena),
      label: Text(
        arena.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      labelStyle: AppTypography.labelS.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      backgroundColor: colors.surfaceRaised,
      side: AppBorders.baseSide(colors),
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
