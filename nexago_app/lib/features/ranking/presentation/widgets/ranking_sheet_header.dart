import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/ranking_list_models.dart';
import 'ranking_filter_chips_row.dart';
import 'ranking_mode_segment.dart';

/// O topo da folha, que gruda sob a barra flutuante: puxador, Equipes |
/// Atletas com o total, e a linha de filtros. Opaco: as linhas passam por
/// baixo.
class RankingSheetHeader extends StatelessWidget {
  const RankingSheetHeader({
    super.key,
    required this.filter,
    required this.sportLabel,
    required this.countLabel,
    required this.onModeChanged,
    required this.onFilterChanged,
    required this.onOpenFilters,
    this.horizontalPadding = AppSpacing.screenH,
  });

  static const _radius = BorderRadius.vertical(
    top: Radius.circular(AppRadii.xl),
  );
  static const _segmentMaxWidth = 216.0;
  static const _segmentShare = 0.62;
  static const _maxTextScale = 1.3;

  final RankingPageFilter filter;
  final String sportLabel;

  /// "248 atletas"; `null` enquanto o total não é conhecido.
  final String? countLabel;
  final ValueChanged<RankingListMode> onModeChanged;
  final ValueChanged<RankingPageFilter> onFilterChanged;
  final VoidCallback onOpenFilters;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: _radius,
        boxShadow: [
          BoxShadow(
            color: colors.black.withValues(alpha: colors.isDark ? 0.4 : 0.1),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: _SheetEdgePainter(
          edge: colors.onSurface.withValues(alpha: 0.14),
          divider: colors.onSurface.withValues(alpha: 0.08),
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _grabber(colors),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: LayoutBuilder(
                  builder: (_, box) => _modeRow(colors, box.maxWidth),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              RankingFilterChipsRow(
                filter: filter,
                sportLabel: sportLabel,
                onChanged: onFilterChanged,
                onOpenFilters: onOpenFilters,
                horizontalPadding: horizontalPadding,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grabber(AppThemeColors colors) {
    return SizedBox(
      height: 20,
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: colors.onSurfaceMuted,
            borderRadius: AppRadii.pillAll,
          ),
        ),
      ),
    );
  }

  Widget _modeRow(AppThemeColors colors, double width) {
    final count = countLabel;
    return Row(
      children: [
        SizedBox(
          width: math.min(_segmentMaxWidth, width * _segmentShare),
          child: RankingModeSegment(
            mode: filter.mode,
            onChanged: onModeChanged,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: count == null
              ? const SizedBox.shrink()
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    count.toUpperCase(),
                    maxLines: 1,
                    style: AppTypography.eyebrow.copyWith(
                      color: colors.onSurfaceMuted,
                      height: 1.2,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Fio de luz na borda de cima (some ao descer a curva) e a divisória
/// embaixo.
class _SheetEdgePainter extends CustomPainter {
  const _SheetEdgePainter({required this.edge, required this.divider});

  final Color edge;
  final Color divider;

  @override
  void paint(Canvas canvas, Size size) {
    const r = AppRadii.xl;
    final arc = Rect.fromLTWH(0, 0, size.width, r);
    canvas
      ..drawPath(
        Path()
          ..moveTo(0.5, r)
          ..arcToPoint(
            const Offset(r, 0.5),
            radius: const Radius.circular(r - 0.5),
          )
          ..lineTo(size.width - r, 0.5)
          ..arcToPoint(
            Offset(size.width - 0.5, r),
            radius: const Radius.circular(r - 0.5),
          ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [edge, edge.withValues(alpha: 0)],
          ).createShader(arc),
      )
      ..drawRect(
        Rect.fromLTWH(0, size.height - 1, size.width, 1),
        Paint()..color = divider,
      );
  }

  @override
  bool shouldRepaint(_SheetEdgePainter old) =>
      old.edge != edge || old.divider != divider;
}
