import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'poster_atoms.dart';

/// "Categorias 8" e a pílula "Ver todas", antes, durante e depois do evento.
class PosterCategoryHeader extends StatelessWidget {
  const PosterCategoryHeader({
    super.key,
    required this.count,
    this.onOpenAll,
    this.hint,
  });

  /// Com menos que isto a seção já mostra quase tudo.
  static const int _minForOpenAll = 4;

  final int count;
  final VoidCallback? onOpenAll;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final onOpenAll = this.onOpenAll;
    final hint = this.hint ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Com texto grande em tela estreita a pílula desce, em vez de
          // cortar o título.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Title(count: count),
              if (onOpenAll != null && count >= _minForOpenAll)
                _OpenAllPill(onTap: onOpenAll),
            ],
          ),
          if (hint.isNotEmpty)
            Text(
              hint,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: context.themeColors.onSurfaceMuted,
                height: 20 / 13,
              ),
            ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // Uma só não precisa de contagem.
    final hasCount = count > 1;
    return Semantics(
      header: true,
      label: hasCount ? 'Categorias, $count' : 'Categorias',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Categorias',
              style: AppTypography.soraRegular(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
                height: 28 / 22,
                letterSpacing: -0.4,
              ),
            ),
            if (hasCount) ...[
              const SizedBox(width: 8),
              Text(
                '$count',
                style: AppTypography.mono(
                  fontSize: 16,
                  color: colors.onSurfaceMuted,
                  height: 28 / 16,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OpenAllPill extends StatelessWidget {
  const _OpenAllPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: 'Ver todas as categorias',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
            decoration: BoxDecoration(
              color: colors.surfaceSheet,
              borderRadius: AppRadii.pillAll,
              border: Border.all(
                color: colors.onSurface.withValues(alpha: 0.14),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ver todas',
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                    height: 18 / 13,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_up_rounded,
                  size: 18,
                  color: posterSecondary(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
