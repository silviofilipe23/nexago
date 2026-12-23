import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';
import 'poster_prize_table.dart';

/// Premiação: a foto do troféu, o total grande e a tabela por categoria.
class PosterPrizesSection extends StatelessWidget {
  const PosterPrizesSection({
    super.key,
    required this.prizes,
    this.onOpenCategory,
  });

  /// Do topo da seção ao total, na largura de referência do desenho.
  static const double _photoRoom = 316;
  static const double _referenceWidth = 390;

  /// Abaixo disto (na escala 1x do texto) o nome da categoria não cabe ao
  /// lado das três colunas: os valores descem para uma segunda linha.
  static const double _tableMinWidth = 330;

  /// "R$ 10.000": o maior valor que cabe legível numa coluna.
  static const int _maxColumnChars = 9;

  final PosterPrizes prizes;
  final ValueChanged<String>? onOpenCategory;

  bool get _hasLongAmount => prizes.rows
      .expand((row) => [row.first, row.second, row.third])
      .any((amount) => (amount?.length ?? 0) > _maxColumnChars);

  @override
  Widget build(BuildContext context) {
    final rows = prizes.rows;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final tableWidth = width - AppSpacing.screenH * 2;
        final photoRoom =
            _photoRoom * math.min(width, _referenceWidth) / _referenceWidth;
        return Stack(
          children: [
            const Positioned.fill(child: ExcludeSemantics(child: _Trophy())),
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                photoRoom,
                AppSpacing.screenH,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Total(prizes: prizes),
                  if (rows.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    PosterPrizeTable(
                      rows: rows,
                      stacked:
                          _hasLongAmount ||
                          tableWidth / textScale < _tableMinWidth,
                      onOpenCategory: onOpenCategory,
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A foto termina dentro da própria seção, já no fundo da tela. Ela fica um
/// ponto para dentro do degradê: com altura fracionada, a borda vazaria como
/// um fio.
class _Trophy extends StatelessWidget {
  const _Trophy();

  static const String _asset = 'assets/images/compete/torneios.webp';
  static const double _heightPerWidth = 1.5;
  static const double _maxHeight = 585;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final canvas = colors.canvas;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = [
          width * _heightPerWidth,
          _maxHeight,
          constraints.maxHeight,
        ].reduce(math.min);
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            height: height,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  // No claro o total é escuro: o fundo fecha antes dele.
                  stops: colors.isDark
                      ? const [0, 0.24, 0.40, 0.60, 0.82]
                      : const [0, 0.16, 0.34, 0.53, 0.70],
                  colors: [
                    canvas,
                    canvas.withValues(alpha: colors.isDark ? 0.10 : 0),
                    canvas.withValues(alpha: 0),
                    canvas.withValues(alpha: colors.isDark ? 0.72 : 0.92),
                    canvas,
                  ],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Image.asset(
                  _asset,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
                      .round(),
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.prizes});

  final PosterPrizes prizes;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      header: true,
      label: 'Premiação, ${prizes.totalLabel} ${prizes.caption}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              prizes.totalLabel,
              maxLines: 1,
              style: AppTypography.soraRegular(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
                letterSpacing: -1.4,
                height: 44 / 40,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            prizes.caption,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: colors.isDark
                  ? posterSecondary(context)
                  : colors.onSurface,
              height: 20 / 14,
            ),
          ),
        ],
      ),
    );
  }
}
