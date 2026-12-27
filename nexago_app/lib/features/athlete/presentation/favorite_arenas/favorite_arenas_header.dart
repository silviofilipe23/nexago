import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import '../../domain/favorite_arenas/favorite_arena_card_view.dart';
import '../../domain/favorite_arenas/favorite_arenas_pile_layout.dart';
import 'favorite_arenas_style.dart';

/// Cabeçalho das favoritas: voltar, título grande com a contagem e, vindo da
/// busca, o dia e a hora pedidos. Com [condense] em 1 o título encolhe para o
/// lado do voltar e o cartão aberto ganha a tela.
class FavoriteArenasHeader extends StatelessWidget {
  const FavoriteArenasHeader({
    super.key,
    required this.onBack,
    this.condense = 0,
    this.count,
    this.search,
    this.inset = 0,
    this.masks = false,
  });

  final VoidCallback onBack;
  final double condense;

  /// Nulo (carregando, erro) ou zero: sem contagem.
  final int? count;

  /// Dia e hora da busca; nulo sem filtro.
  final ({String day, String time})? search;

  /// Folga lateral da largura de leitura, no tablet.
  final double inset;

  /// A pilha rola: o cabeçalho cobre o que passa por baixo.
  final bool masks;

  static const double _button = 44;

  /// O título já é grande; acima disso ele encostaria na pilha.
  static const double _maxTextScale = 1.3;
  static const double _condensedScale = 0.6;

  static TextStyle _titleStyle(Color color) => AppTypography.soraRegular(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        height: 36 / 30,
        color: color,
      ).copyWith(wordSpacing: FavoriteCardText.wordSpacing);

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        child: LayoutBuilder(builder: _layout),
      );

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final colors = context.themeColors;
    final scaler = MediaQuery.textScalerOf(context);
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final width = constraints.maxWidth - 2 * inset;
    final top = topInset + 4;

    Size measure(InlineSpan span) {
      final painter = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final size = painter.size;
      painter.dispose();
      return size;
    }

    const titleText = 'Arenas favoritas';
    final titleStyle = _titleStyle(colors.onSurface);
    final title = measure(TextSpan(text: titleText, style: titleStyle));

    final countSpan = _countSpan(colors.onSurfaceMuted);
    final countSize = countSpan == null ? Size.zero : measure(countSpan);

    // Dia e hora numa linha; se apertar o título encolhido, em duas.
    final searchStyle = AppTypography.mono(
      fontSize: 13,
      height: 18 / 13,
      color: colors.onSurface,
    );
    final condensedLeft = 16 + _button + 12;
    final condensedRoom = width - condensedLeft - 20;
    var searchText = '';
    var searchWidth = 0.0;
    if (search case final search?) {
      searchText = '${search.day}, ${search.time}';
      searchWidth =
          24 + measure(TextSpan(text: searchText, style: searchStyle)).width;
      if (searchWidth + 12 + title.width * _condensedScale > condensedRoom) {
        searchText = '${search.day}\n${search.time}';
        searchWidth =
            24 + measure(TextSpan(text: searchText, style: searchStyle)).width;
      }
    }

    final largeScale = math.min(
      1.0,
      (width - 40 - (countSpan == null ? 0 : countSize.width + 12)) /
          title.width,
    );
    final smallScale = math.min(
      _condensedScale,
      (condensedRoom - (searchWidth == 0 ? 0 : searchWidth + 12)) / title.width,
    );

    final t = condense.clamp(0.0, 1.0);
    double mix(double from, double to) => from + (to - from) * t;
    final largeTop = topInset + 54;
    final smallHeight = title.height * smallScale + countSize.height + 1;
    final smallTop = top + (_button - smallHeight) / 2;
    // O título sobe atrasado e anda para o lado adiantado: dá a volta no botão.
    final titleTop = largeTop + (smallTop - largeTop) * t * t;
    final titleLeft =
        20 + math.min(condensedLeft - 20, (condensedLeft - 20) * 2.3 * t);
    final countTop = mix(
      largeTop + (title.height * largeScale - countSize.height) / 2 + 1,
      smallTop + title.height * smallScale + 1,
    );
    final countLeft = mix(width - 20 - countSize.width, condensedLeft);
    // A contagem some no caminho e reaparece embaixo do título.
    final countOpacity = math.max(1 - 3 * t, 3 * t - 2).clamp(0.0, 1.0);

    return SizedBox(
      height: topInset +
          mix(
            FavoritePileMetrics.closedHeaderExtent,
            FavoritePileMetrics.openHeaderExtent,
          ),
      child: Stack(
        children: [
          if (masks)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        colors.canvas.withValues(alpha: 0),
                        colors.canvas,
                      ],
                      stops: const [0, 0.12],
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: inset + titleLeft,
            top: titleTop,
            child: IgnorePointer(
              child: Transform.scale(
                scale: mix(largeScale, smallScale),
                alignment: Alignment.topLeft,
                child: Semantics(
                  header: true,
                  child: Text(titleText, maxLines: 1, style: titleStyle),
                ),
              ),
            ),
          ),
          if (countSpan != null)
            Positioned(
              left: inset + countLeft,
              top: countTop,
              child: IgnorePointer(
                child: Opacity(
                  opacity: countOpacity,
                  alwaysIncludeSemantics: true,
                  child: Text.rich(
                    countSpan,
                    key: const Key('favorite-arenas-count'),
                    maxLines: 1,
                  ),
                ),
              ),
            ),
          if (searchText.isNotEmpty)
            Positioned(
              right: inset + 20,
              top: top,
              height: _button,
              child: IgnorePointer(
                child: Semantics(
                  container: true,
                  label: 'Horário da busca: '
                      '${searchText.replaceAll('\n', ', ')}',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 18,
                        color: colors.onSurfaceMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        searchText,
                        key: const Key('favorite-arenas-search'),
                        textAlign: TextAlign.right,
                        style: searchStyle,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            left: inset + 16,
            top: top,
            child: _BackButton(onTap: onBack),
          ),
        ],
      ),
    );
  }

  TextSpan? _countSpan(Color color) {
    final count = this.count;
    if (count == null || count == 0) return null;
    final (:number, :noun) = favoriteArenasCount(count);
    return TextSpan(
      style: AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 18 / 13,
        color: color,
      ),
      children: [
        TextSpan(
          text: number,
          style: AppTypography.mono(fontWeight: FontWeight.w600),
        ),
        TextSpan(text: ' $noun'),
      ],
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Tooltip(
      message: 'Voltar',
      excludeFromSemantics: true,
      child: PosterPressable(
        key: const Key('favorite-arenas-back'),
        semanticLabel: 'Voltar',
        onTap: onTap,
        child: Container(
          width: FavoriteArenasHeader._button,
          height: FavoriteArenasHeader._button,
          decoration: BoxDecoration(
            color: colors.surfaceRaised,
            shape: BoxShape.circle,
            border: AppBorders.base(colors),
          ),
          child: Icon(
            Icons.chevron_left_rounded,
            size: 26,
            color: colors.onSurface,
          ),
        ),
      ),
    );
  }
}
