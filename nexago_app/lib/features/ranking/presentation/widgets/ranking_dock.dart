import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/ranking_display_helpers.dart';
import '../../domain/ranking_field.dart';
import '../../domain/ranking_list_models.dart';
import '../../domain/ranking_movement.dart';
import 'ranking_movement_indicator.dart';
import 'ranking_podium.dart' show RankingAvatarGroup;
import 'ranking_pressable.dart';

/// A doca de vidro: onde o atleta está no ranking e "Compartilhar". O toque
/// na posição leva até a linha dele na lista.
class RankingDock extends StatelessWidget {
  const RankingDock({
    super.key,
    required this.entry,
    required this.total,
    required this.change,
    required this.onLocate,
    required this.onShare,
  });

  static const height = 64.0;
  static const _sideGap = 12.0;
  static const _maxWidth = 480.0;

  /// Quanto o véu passa acima da doca.
  static const _veilRise = 22.0;

  /// Texto maior que isto não cabe na altura da doca.
  static const _maxTextScale = 1.3;

  /// Mais estreita que isto, o "Compartilhar" fica só com o ícone.
  static const _compactWidth = 330.0;

  final RankingListEntry entry;

  /// Quantos estão no recorte.
  final int total;
  final RankingStageChange change;
  final VoidCallback onLocate;
  final VoidCallback onShare;

  static double _bottomGap(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    return inset > 0 ? inset : AppSpacing.md;
  }

  /// Quanto da tela a doca toma embaixo: é o que a lista reserva no fim.
  static double extentOf(BuildContext context) => height + _bottomGap(context);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      height: extentOf(context) + _veilRise,
      child: Stack(
        children: [
          // O véu apaga as linhas que passam por trás e abaixo da doca.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      colors.surfaceCard.withValues(alpha: 0),
                      colors.surfaceCard,
                    ],
                    stops: const [0, 0.5],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: _sideGap,
            right: _sideGap,
            bottom: _bottomGap(context),
            height: height,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: _glass(context, colors),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glass(BuildContext context, AppThemeColors colors) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadii.pillAll,
        boxShadow: AppShadows.floating(colors),
      ),
      child: ClipRRect(
        borderRadius: AppRadii.pillAll,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              // Sheet no escuro; no claro, o card branco sobre a lista branca
              // precisa da borda e da sombra para se soltar.
              color: (colors.isDark ? colors.surfaceSheet : colors.surfaceCard)
                  .withValues(alpha: 0.78),
              borderRadius: AppRadii.pillAll,
              border: Border.all(
                color: colors.onSurface.withValues(alpha: 0.12),
              ),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: _maxTextScale,
              child: LayoutBuilder(
                builder: (context, box) => Padding(
                  padding: const EdgeInsets.only(left: 12, right: 10),
                  child: Row(
                    children: [
                      Expanded(child: _position(colors)),
                      const SizedBox(width: AppSpacing.sm),
                      _shareButton(compact: box.maxWidth < _compactWidth),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _position(AppThemeColors colors) {
    final points = formatRankingPoints(entry.points);
    final top = rankingTopPercent(rank: entry.rank, total: total);
    return RankingPressable(
      key: const Key('ranking-dock-position'),
      semanticLabel: [
        'Ir para a minha posição: ${entry.rank}º',
        '$points pontos',
        if (top != null) 'top $top%',
        if (rankingStageChangeSpoken(change) case final spoken?) spoken,
      ].join(', '),
      onTap: onLocate,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            RankingAvatarGroup(entry: entry, size: 40),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _line(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Você · ${entry.rank}º',
                          style: AppTypography.soraRegular(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: colors.onSurface,
                            height: 20 / 14,
                          ),
                        ),
                        if ((change.movement ?? 0) != 0) ...[
                          const SizedBox(width: AppSpacing.sm),
                          RankingMovementIndicator(
                            change: change,
                            showSteady: false,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  _line(
                    Text(
                      top == null ? '$points PTS' : '$points PTS · TOP $top%',
                      style: AppTypography.mono(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                        height: 1.2,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Posição e pontos encolhem para caber: número cortado mentiria.
  Widget _line(Widget child) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: child,
      );

  Widget _shareButton({required bool compact}) {
    return RankingPressable(
      key: const Key('ranking-share-position'),
      semanticLabel: 'Compartilhar minha posição',
      onTap: onShare,
      child: Container(
        height: 44,
        constraints: const BoxConstraints(minWidth: 44),
        padding: compact
            ? EdgeInsets.zero
            : const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.lg),
        decoration: const BoxDecoration(
          color: AppColors.brand,
          borderRadius: AppRadii.pillAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.ios_share_rounded,
              size: 18,
              color: AppColors.black,
            ),
            if (!compact) ...[
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Compartilhar',
                maxLines: 1,
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  color: AppColors.black,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
