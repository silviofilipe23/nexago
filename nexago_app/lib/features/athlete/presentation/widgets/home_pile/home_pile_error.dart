import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'home_pile_card_frame.dart';
import 'home_pile_geometry.dart';

/// Nada para mostrar porque a busca falhou. Ocupa o lugar do cartão da frente
/// para a tela não mudar de forma quando os dados chegarem.
class HomePileError extends StatelessWidget {
  const HomePileError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  /// Já traduzida por `friendlyErrorMessage`.
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return LayoutBuilder(
      builder: (context, box) => Padding(
        padding: EdgeInsets.only(top: _geometryOf(box).peek),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.isDark ? colors.surfaceRaised : colors.surfaceCard,
            borderRadius: BorderRadius.circular(kHomePileCardRadius),
            border: Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxl,
                vertical: AppSpacing.md,
              ),
              child: _content(
                colors,
                isRoomy: _geometryOf(box).cardHeight >= _heightWithIcon,
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _heightWithIcon = 240.0;

  HomePileGeometry _geometryOf(BoxConstraints box) =>
      HomePileGeometry(area: box.biggest);

  Widget _content(AppThemeColors colors, {required bool isRoomy}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (isRoomy) ...[
        Icon(Icons.cloud_off_rounded, size: 40, color: colors.onSurfaceMuted),
        const SizedBox(height: AppSpacing.md),
      ],
      Semantics(
        liveRegion: true,
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTypography.soraRegular(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            height: 1.35,
            color: colors.onSurface,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      FilledButton(
        onPressed: onRetry,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
          backgroundColor: colors.onSurface,
          foregroundColor: colors.canvas,
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.pillAll),
        ),
        child: const Text('Tentar de novo'),
      ),
    ],
  );
}
