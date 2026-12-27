import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../arenas/presentation/widgets/dashed_rrect_painter.dart';
import '../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import '../../domain/favorite_arenas/favorite_arenas_pile_layout.dart';
import 'favorite_arenas_style.dart';

/// Nenhuma favorita: a carteira vazia, com o contorno dos cartões que ainda
/// vão chegar e o caminho para a busca perto do polegar.
class FavoriteArenasEmpty extends StatelessWidget {
  const FavoriteArenasEmpty({
    super.key,
    required this.viewport,
    required this.inset,
    required this.onSearch,
  });

  final FavoritePileViewport viewport;
  final double inset;
  final VoidCallback onSearch;

  static const double _minCardHeight = 320;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final top = viewport.closedTop;
    final cardTop = top + 122;
    final foot = math.max(
      viewport.foot,
      cardTop + _minCardHeight * viewport.textGrowth,
    );

    Widget outline(double alpha, Color fill, {Widget? child}) => CustomPaint(
          foregroundPainter: DashedRRectPainter(
            color: colors.onSurfaceMuted.withValues(alpha: alpha),
            radius: AppRadii.xl,
            strokeWidth: 1.5,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: AppRadii.xlAll,
            ),
            child: child,
          ),
        );

    return SingleChildScrollView(
      child: SizedBox(
        height: foot + viewport.height - viewport.foot,
        child: Stack(
          children: [
            Positioned(
              left: inset + 28,
              right: inset + 28,
              top: top + 2,
              height: 120,
              child: outline(0.22, colors.canvas),
            ),
            Positioned(
              left: inset + 22,
              right: inset + 22,
              top: top + 62,
              height: 120,
              child: outline(
                0.36,
                Color.lerp(colors.canvas, colors.surfaceCard, 0.5)!,
              ),
            ),
            Positioned(
              left: inset + 16,
              right: inset + 16,
              top: cardTop,
              height: foot - cardTop,
              child: outline(
                0.6,
                colors.surfaceCard,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  child: Column(
                    children: [
                      Expanded(child: Center(child: _message(colors))),
                      const SizedBox(height: 16),
                      _searchButton(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _message(AppThemeColors colors) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CustomPaint(size: Size.square(72), painter: _HeartPainter()),
          const SizedBox(height: 24),
          Text(
            'Nenhuma arena favorita',
            textAlign: TextAlign.center,
            style: AppTypography.titleL.copyWith(
              letterSpacing: -0.6,
              wordSpacing: FavoriteCardText.wordSpacing,
              height: 28 / 22,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(
              'Toque no coração de uma arena e o cartão dela vem para cá',
              textAlign: TextAlign.center,
              style: AppTypography.soraRegular(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                height: 22 / 15,
                color: colors.onSurfaceMuted,
              ),
            ),
          ),
        ],
      );

  Widget _searchButton() => PosterPressable(
        key: const Key('favorite-arenas-search-button'),
        semanticLabel: 'Buscar arenas',
        onTap: onSearch,
        child: Container(
          width: double.infinity,
          height: 56,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.brand,
            borderRadius: AppRadii.pillAll,
          ),
          child: Text(
            'Buscar arenas',
            style: FavoriteCardText.button(AppColors.canvas),
          ),
        ),
      );
}

/// Coração em contorno. O ícone do Material tem o entalhe cortado reto, o que
/// aparece neste tamanho.
class _HeartPainter extends CustomPainter {
  const _HeartPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 24)
      ..drawPath(
        Path()
          ..moveTo(12, 20.2)
          ..cubicTo(7, 15.9, 3, 12.4, 3, 8.6)
          ..cubicTo(3, 6, 5, 4, 7.5, 4)
          ..cubicTo(9.3, 4, 11, 4.9, 12, 6.4)
          ..cubicTo(13, 4.9, 14.7, 4, 16.5, 4)
          ..cubicTo(19, 4, 21, 6, 21, 8.6)
          ..cubicTo(21, 12.4, 17, 15.9, 12, 20.2)
          ..close(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.75
          ..strokeJoin = StrokeJoin.round
          ..color = FavoriteCardColors.heart,
      );
  }

  @override
  bool shouldRepaint(_HeartPainter oldDelegate) => false;
}

/// Com uma favorita só, o lugar do próximo cartão na pilha é o convite para
/// buscar outra arena.
class FavoriteArenasSearchSlot extends StatelessWidget {
  const FavoriteArenasSearchSlot({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      key: const Key('favorite-arenas-search-slot'),
      semanticLabel: 'Buscar arenas',
      onTap: onTap,
      child: CustomPaint(
        painter: DashedRRectPainter(
          color: colors.onSurfaceMuted.withValues(alpha: 0.4),
          radius: AppRadii.xl,
          strokeWidth: 1.5,
        ),
        child: Center(
          child: Text(
            'Buscar arenas',
            style: AppTypography.titleS.copyWith(
              fontSize: 15,
              letterSpacing: -0.2,
              color: colors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
