import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'podium_dock_rail.dart';

/// A barra do polegar: o trilho de categorias e a única ação laranja da tela.
/// Vai por cima da rolagem, encostada embaixo.
class PodiumDock extends StatelessWidget {
  const PodiumDock({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelectCategory,
    required this.action,
    required this.onAction,
  });

  static const double _buttonHeight = 56;
  static const double _topWithRail = 8;
  static const double _topAlone = 16;
  static const double _railGap = 12;
  static const double _bottomGap = 20;
  static const double _insetGap = 4;
  static const double _iconSize = 22;
  static const double _disabledOpacity = 0.4;

  /// Texto maior que isto não cabe na altura do trilho e do botão.
  static const double _maxTextScale = 1.3;

  final List<PodiumCategoryView> categories;
  final String selectedCategoryId;
  final ValueChanged<String> onSelectCategory;

  /// Ação da categoria ativa.
  final PodiumActionView action;

  /// Nulo desabilita o botão.
  final VoidCallback? onAction;

  bool get _hasRail => categories.length > 1;

  static double _bottomPadding(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return inset > 0 ? inset + _insetGap : _bottomGap;
  }

  /// Altura que a barra ocupa, com a área segura: é o que a página reserva no
  /// fim da rolagem. [hasRail] é "há mais de uma categoria".
  static double heightOf(BuildContext context, {required bool hasRail}) {
    final top = hasRail
        ? _topWithRail + PodiumDockRail.height + _railGap
        : _topAlone;
    return top + _buttonHeight + _bottomPadding(context);
  }

  @override
  Widget build(BuildContext context) {
    return _DockSurface(
      height: heightOf(context, hasRail: _hasRail),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        child: NexaContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: _hasRail ? _topWithRail : _topAlone),
              if (_hasRail) ...[
                PodiumDockRail(
                  categories: categories,
                  selectedCategoryId: selectedCategoryId,
                  onSelect: onSelectCategory,
                ),
                const SizedBox(height: _railGap),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenH,
                ),
                child: _button(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button() {
    return Opacity(
      opacity: onAction == null ? _disabledOpacity : 1,
      child: PosterPillButton(
        label: action.label,
        onTap: onAction,
        height: _buttonHeight,
        expand: true,
        leading: Icon(
          switch (action.kind) {
            PodiumActionKind.sharePodium ||
            PodiumActionKind.shareCampaign => Icons.ios_share_rounded,
            PodiumActionKind.openBracket => Icons.account_tree_outlined,
          },
          size: _iconSize,
          color: AppColors.black,
        ),
      ),
    );
  }
}

/// Superfície de cantos arredondados em cima, com desfoque do que passa atrás.
class _DockSurface extends StatelessWidget {
  const _DockSurface({required this.height, required this.child});

  static const double _blur = 16;
  static const double _fillAlpha = 0.92;
  static const double _shadowBlur = 32;
  static const Offset _shadowOffset = Offset(0, -16);
  static const BorderRadius _radius = BorderRadius.vertical(
    top: Radius.circular(AppRadii.xl),
  );

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: [
          BoxShadow(
            // No escuro o conteúdo apaga no fundo; no claro, só um relevo.
            color: AppColors.black.withValues(
              alpha: colors.isDark ? 0.72 : 0.08,
            ),
            offset: _shadowOffset,
            blurRadius: _shadowBlur,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: _blur, sigmaY: _blur),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: colors.surfaceCard.withValues(alpha: _fillAlpha),
              borderRadius: _radius,
              border: Border(top: AppBorders.strongSide(colors)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
