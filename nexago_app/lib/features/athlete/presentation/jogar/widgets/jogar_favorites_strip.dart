import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../arenas/domain/arena_list_item.dart';
import '../../../../arenas/presentation/arena_booking_navigation.dart';
import '../../../domain/favorites_providers.dart';
import 'jogar_favorite_tile.dart';
import 'jogar_look.dart';

/// Quantas favoritas viram ladrilho; o resto fica na lista completa. No
/// celular cabem duas lado a lado.
const int _phoneMaxTiles = 2;
const int _wideMaxTiles = 3;

const double _headerMinHeight = 60;

/// "Arenas favoritas" no fim do hub: atalho para reservar de novo em uma arena
/// salva. Sem favoritas, explica como salvar. O cabeçalho abre a lista
/// completa.
class JogarFavoritesStrip extends ConsumerWidget {
  const JogarFavoritesStrip({
    super.key,
    required this.onOpenAll,
    required this.fallbackArt,
    this.wide = false,
  });

  final VoidCallback onOpenAll;

  /// Arte do ladrilho da arena sem capa e sem esporte conhecido.
  final String fallbackArt;

  /// Tablet: cabem três ladrilhos.
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final arenas = ref.watch(favoriteArenasProvider).valueOrNull ?? const [];
    final shown = arenas.take(wide ? _wideMaxTiles : _phoneMaxTiles).toList();

    return CustomPaint(
      foregroundPainter: JogarEdgeLight.card(colors),
      child: Material(
        key: const Key('jogar-favorites'),
        color: JogarLook.card(colors),
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(JogarLook.cardRadius),
        child: Ink(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.85, -0.85),
              colors: [
                colors.brand.withValues(alpha: colors.isDark ? 0.20 : 0.10),
                colors.brand.withValues(alpha: 0),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(JogarLook.tileInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(
                  subtitle: arenas.isEmpty
                      ? 'Toque no coração de uma arena para salvar aqui'
                      : 'Reserve de novo em um toque',
                  onTap: onOpenAll,
                ),
                if (shown.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  _Tiles(arenas: shown, fallbackArt: fallbackArt, wide: wide),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles(
      {required this.arenas, required this.fallbackArt, required this.wide});

  final List<ArenaListItem> arenas;
  final String fallbackArt;
  final bool wide;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, arena) in arenas.indexed) ...[
              if (i > 0) const SizedBox(width: JogarLook.tileInset),
              Expanded(
                child: JogarFavoriteTile(
                  key: Key('jogar-favorite-${arena.id}'),
                  arena: arena,
                  fallbackArt: fallbackArt,
                  wide: wide,
                  onTap: () => openArenaDetail(context, arena),
                ),
              ),
            ],
          ],
        ),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.subtitle, required this.onTap});

  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return InkWell(
      key: const Key('jogar-favorites-all'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(JogarLook.tileRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _headerMinHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
          child: Row(
            children: [
              Icon(Icons.favorite_rounded, size: 28, color: colors.brandText),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Arenas favoritas',
                      style: AppTypography.titleM.copyWith(
                        fontSize: 17,
                        height: 1.25,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.bodyS.copyWith(
                        letterSpacing: 0,
                        fontSize: 13,
                        height: 1.35,
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
