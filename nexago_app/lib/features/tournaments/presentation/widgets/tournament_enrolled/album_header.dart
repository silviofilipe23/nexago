import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'album_mode_toggle.dart';
import 'album_palette.dart';

/// Cabeçalho da categoria, que rola com a grade: o nome grande (abre a folha
/// "Categorias"), a contagem, as vagas e o controle "Duplas | Atletas".
///
/// Já traz a margem lateral da tela e a largura máxima de leitura.
class AlbumHeader extends StatelessWidget {
  const AlbumHeader({
    super.key,
    required this.category,
    required this.mode,
    required this.onModeChanged,
    required this.onOpenCategories,
  });

  static const double _lineGap = 2;

  final EnrolledAlbumCategory category;
  final AlbumMode mode;
  final ValueChanged<AlbumMode> onModeChanged;
  final VoidCallback onOpenCategories;

  @override
  Widget build(BuildContext context) {
    return NexaContentWidth(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _CategoryButton(
                name: category.name,
                onTap: onOpenCategories,
              ),
            ),
            const SizedBox(height: _lineGap),
            // O Wrap desce o controle sozinho quando os dois não cabem lado a
            // lado (tela estreita, fonte grande).
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: [
                _Counts(category: category),
                if (category.hasModes)
                  AlbumModeToggle(
                    unitLabel: category.unitLabel,
                    mode: mode,
                    onChanged: onModeChanged,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({required this.name, required this.onTap});

  static const double _minHeight = 44;
  static const double _arrowSize = 28;
  static const double _arrowGap = AppSpacing.xs;
  static const EdgeInsets _linePadding = EdgeInsets.symmetric(vertical: 6);
  static const int _maxLines = 2;

  /// Do tamanho do desenho ao menor aceito: o nome comprido encolhe até caber
  /// em duas linhas antes de cortar.
  static const List<double> _fontSizes = [29, 26, 23, 20];
  static const double _lineHeight = 32 / 26;

  final String name;
  final VoidCallback onTap;

  static TextStyle _style(double fontSize, Color color) =>
      AppTypography.soraRegular(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        color: color,
        height: _lineHeight,
        letterSpacing: -1,
      );

  double _fontSizeFor(BuildContext context, double maxWidth) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: _maxLines,
    );
    final ink = AlbumPalette.of(context).ink;
    final fitting = _fontSizes.firstWhere((size) {
      painter
        ..text = TextSpan(text: name, style: _style(size, ink))
        ..layout(maxWidth: maxWidth);
      return !painter.didExceedMaxLines;
    }, orElse: () => _fontSizes.last);
    painter.dispose();
    return fitting;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: PosterPressable(
        onTap: onTap,
        semanticLabel: '$name, trocar de categoria',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _minHeight),
          child: LayoutBuilder(
            builder: (context, constraints) => _content(
              context,
              _fontSizeFor(
                context,
                constraints.maxWidth - _arrowGap - _arrowSize,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, double fontSize) {
    final palette = AlbumPalette.of(context);
    final lineBox =
        MediaQuery.textScalerOf(context).scale(fontSize) * _lineHeight;
    return Row(
      mainAxisSize: MainAxisSize.min,
      // A seta acompanha a última linha quando o nome quebra.
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: Padding(
            padding: _linePadding,
            child: Text(
              name,
              maxLines: _maxLines,
              overflow: TextOverflow.ellipsis,
              textWidthBasis: TextWidthBasis.longestLine,
              style: _style(fontSize, palette.ink),
            ),
          ),
        ),
        const SizedBox(width: _arrowGap),
        Padding(
          padding: _linePadding,
          child: SizedBox(
            height: lineBox,
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: _arrowSize,
              color: palette.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.category});

  final EnrolledAlbumCategory category;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final spotsLine = category.spotsLine ?? '';
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AlbumModeToggle.height),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.countLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.mono(
              fontSize: 15,
              color: palette.ink,
              height: 20 / 15,
              letterSpacing: -0.3,
            ),
          ),
          if (spotsLine.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              spotsLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.tone(category.spotsTone),
                height: 20 / 14,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
