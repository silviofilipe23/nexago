import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/nexa_skeleton.dart';
import '../../domain/ranking_display_helpers.dart';
import '../../domain/ranking_list_models.dart';
import '../../domain/ranking_movement.dart';
import 'ranking_movement_indicator.dart';
import 'ranking_podium.dart' show RankingAvatarGroup;

/// Linha da classificação na folha do ranking, de borda a borda. A de quem
/// está vendo leva a tinta da marca e o selo "VOCÊ".
class RankingRow extends StatelessWidget {
  const RankingRow({
    super.key,
    required this.entry,
    required this.change,
    required this.height,
    this.onTap,
    this.showDivider = true,
    this.horizontalPadding = AppSpacing.screenH,
  });

  static const _minHeight = 64.0;
  static const _verticalRoom = 28.0;
  static const _rankWidth = 28.0;
  static const _avatarSize = 40.0;
  static const _lineGap = 4.0;
  static const _nameSize = 14.0;
  static const _nameLine = 20 / 14;
  static const _metaSize = 10.0;
  static const _metaLine = 1.2;
  static const _tagMaxTextScale = 1.4;
  static const _pointsMaxTextScale = 1.6;

  final RankingListEntry entry;
  final RankingStageChange change;

  /// Ver [heightOf]: a lista tem altura de linha fixa.
  final double height;
  final VoidCallback? onTap;

  /// Falso na primeira linha.
  final bool showDivider;

  /// Recuo da coluna de leitura; a tinta do realce segue de borda a borda.
  final double horizontalPadding;

  /// Altura de toda linha. Fixa por lista (é o que permite rolar direto até a
  /// posição de alguém), mas cresce com a fonte do sistema.
  static double heightOf(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final text = scaler.scale(_nameSize) * _nameLine +
        _lineGap +
        scaler.scale(_metaSize) * _metaLine;
    return math.max(_minHeight, (text + _verticalRoom).ceilToDouble());
  }

  String get _semanticLabel => [
        '${entry.rank}º lugar: ${entry.displayName}'
            '${entry.isCurrentUser ? ', você' : ''}',
        '${formatRankingPoints(entry.points)} pontos',
        if (entry.subtitle.trim().isNotEmpty) entry.subtitle.trim(),
        if (rankingStageChangeSpoken(change) case final spoken?) spoken,
      ].join(', ');

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final mine = entry.isCurrentUser;
    return Semantics(
      container: true,
      button: onTap != null,
      label: _semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color:
            mine ? AppColors.brand.withValues(alpha: 0.12) : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashFactory: NoSplash.splashFactory,
          highlightColor: colors.onSurface.withValues(alpha: 0.05),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Row(
                children: [
                  _rank(colors),
                  RankingAvatarGroup(entry: entry, size: _avatarSize),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: _content(context, colors)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rank(AppThemeColors colors) {
    return SizedBox(
      width: _rankWidth,
      child: Padding(
        padding: const EdgeInsets.only(right: 2),
        // Posição de 4 dígitos encolhe em vez de empurrar o avatar.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '${entry.rank}',
            style: AppTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: entry.isCurrentUser
                  ? colors.brandText
                  : colors.onSurfaceMuted,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }

  /// Nome e pontos, com a divisória em cima: ela começa no nome.
  Widget _content(BuildContext context, AppThemeColors colors) {
    final mine = entry.isCurrentUser;
    // Com a fonte do sistema bem ampliada, o selo tomaria o lugar do nome; a
    // tinta da linha já diz de quem é.
    final roomForTag = MediaQuery.textScalerOf(context).scale(_nameSize) <=
        _nameSize * _tagMaxTextScale;
    final subtitle = entry.subtitle.trim();
    return DecoratedBox(
      decoration: BoxDecoration(
        border: showDivider
            ? Border(
                top: BorderSide(
                  color: colors.onSurface.withValues(alpha: 0.08),
                ),
              )
            : null,
      ),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.soraRegular(
                            fontSize: _nameSize,
                            color: colors.onSurface,
                            height: _nameLine,
                          ),
                        ),
                      ),
                      if (mine && roomForTag) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'VOCÊ',
                          style: AppTypography.eyebrow.copyWith(
                            color: colors.brandText,
                            height: 1,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: _lineGap),
                    Text(
                      subtitle.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(
                        fontSize: _metaSize,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurfaceMuted,
                        height: _metaLine,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            // Número não quebra nem corta: a partir daqui quem cresce é só o
            // nome, senão os pontos tomariam a linha.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: _pointsMaxTextScale,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRankingPoints(entry.points),
                    maxLines: 1,
                    softWrap: false,
                    style: AppTypography.mono(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: mine ? colors.brandText : colors.onSurface,
                      height: 20 / 16,
                    ),
                  ),
                  // Etapa desconhecida: sem variação e sem o vão dela.
                  if (change.movement != null || change.debut) ...[
                    const SizedBox(height: _lineGap),
                    RankingMovementIndicator(change: change),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A linha enquanto a lista carrega.
class RankingRowSkeleton extends StatelessWidget {
  const RankingRowSkeleton({
    super.key,
    this.horizontalPadding = AppSpacing.screenH,
  });

  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: const Row(
        children: [
          SizedBox(
            width: RankingRow._rankWidth,
            child: Align(
              alignment: Alignment.centerLeft,
              child: NexaSkeleton(width: 14, height: 12),
            ),
          ),
          NexaSkeleton.circle(size: RankingRow._avatarSize),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NexaSkeleton(width: 140),
                SizedBox(height: AppSpacing.sm),
                NexaSkeleton(width: 100, height: 10),
              ],
            ),
          ),
          NexaSkeleton(width: 44),
        ],
      ),
    );
  }
}
