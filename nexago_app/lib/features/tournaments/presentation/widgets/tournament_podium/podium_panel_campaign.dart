import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import '../tournament_poster/poster_atoms.dart';

/// A campanha em degrauzinhos: uma coluna por fase, cada uma mais alta que a
/// anterior, a que decidiu a colocação na cor da medalha.
class PodiumCampaignSteps extends StatelessWidget {
  const PodiumCampaignSteps({
    super.key,
    required this.campaign,
    required this.accent,
    required this.onAccent,
    this.onOpenStage,
  });

  static const double _gap = 2;

  /// Quatro colunas em 360 de largura: acima disto "Semifinal" partiria.
  static const double _maxTextScale = 1.3;

  final PodiumCampaignView campaign;
  final Color accent;
  final Color onAccent;
  final ValueChanged<PodiumCampaignStageView>? onOpenStage;

  @override
  Widget build(BuildContext context) {
    final stages = campaign.stages;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _CampaignHeading(summary: campaign.summary),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < stages.length; i++) ...[
                if (i > 0) const SizedBox(width: _gap),
                Expanded(child: _stageAt(i)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _stageAt(int index) {
    final stage = campaign.stages[index];
    final last = campaign.stages.length - 1;
    final open = onOpenStage;
    final column = _StageColumn(
      stage: stage,
      // Fase única já nasce no topo.
      climb: last == 0 ? 1 : index / last,
      fill: stage.isDecisive ? accent : null,
      ink: stage.isDecisive ? onAccent : null,
    );
    if (open == null || stage.matchId == null) {
      return MergeSemantics(child: column);
    }
    return PosterPressable(
      onTap: () => open(stage),
      semanticLabel: [
        stage.label,
        stage.score,
        if (stage.outcome.isNotEmpty) stage.outcome,
      ].join(', '),
      child: column,
    );
  }
}

class _CampaignHeading extends StatelessWidget {
  const _CampaignHeading({required this.summary});

  final String summary;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Campanha',
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: 15,
              color: context.themeColors.onSurface,
              height: 20 / 15,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            summary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: posterSecondary(context),
              height: 18 / 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _StageColumn extends StatelessWidget {
  const _StageColumn({
    required this.stage,
    required this.climb,
    this.fill,
    this.ink,
  });

  static const double _lowest = 32;
  static const double _highest = 60;
  static const double _scoreSize = 15;

  final PodiumCampaignStageView stage;

  /// 0 = o degrau mais baixo, 1 = o mais alto.
  final double climb;

  /// Nulos = superfície e texto do tema.
  final Color? fill;
  final Color? ink;

  /// Com a fonte do sistema maior os degraus crescem junto com o placar.
  double _grow(BuildContext context) => math.max(
    1,
    MediaQuery.textScalerOf(context).scale(_scoreSize) / _scoreSize,
  );

  @override
  Widget build(BuildContext context) {
    final grow = _grow(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Todas as colunas reservam a altura do degrau mais alto: os blocos
        // assentam na mesma base e os rótulos começam na mesma linha.
        SizedBox(
          height: _highest * grow,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: _block(
              context,
              (_lowest + (_highest - _lowest) * climb) * grow,
            ),
          ),
        ),
        const SizedBox(height: 6),
        _caption(context, stage.label, isLabel: true),
        if (stage.outcome.isNotEmpty) _caption(context, stage.outcome),
      ],
    );
  }

  Widget _block(BuildContext context, double height) {
    final colors = context.themeColors;
    return Container(
      height: height,
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      color: fill ?? colors.surfaceSheet,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          stage.score,
          maxLines: 1,
          style: AppTypography.mono(
            fontSize: _scoreSize,
            color: ink ?? colors.onSurface,
            height: 20 / _scoreSize,
          ),
        ),
      ),
    );
  }

  Widget _caption(BuildContext context, String text, {bool isLabel = false}) {
    final colors = context.themeColors;
    return Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: isLabel ? FontWeight.w600 : FontWeight.w500,
        color: isLabel ? colors.onSurface : colors.onSurfaceMuted,
        height: 17 / 13,
        letterSpacing: -0.2,
      ),
    );
  }
}
