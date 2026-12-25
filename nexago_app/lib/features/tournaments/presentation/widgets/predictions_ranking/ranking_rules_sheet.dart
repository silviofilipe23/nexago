import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_scoring.dart';
import 'ranking_palette.dart';
import 'ranking_sheet_frame.dart';

/// Sobe a folha "Como pontuar".
Future<void> showPredictionRulesSheet(BuildContext context) => showRankingSheet(
  context,
  builder: (_) => const RankingSheetFrame(
    heading: RankingSheetTitle.sheet('Como pontuar'),
    body: _Rules(),
  ),
);

String _pointsUnit(int value) => value == 1 ? 'ponto' : 'pontos';

class _Rules extends StatelessWidget {
  const _Rules();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _PointsRule(
        points: kPredictionMatchPickPoints,
        title:
            '${_pointsUnit(kPredictionMatchPickPoints)} '
            'por vencedor certo',
        detail: 'Vale para cada partida do torneio.',
      ),
      _PointsRule(
        points: kPredictionChampionTotalPoints,
        title: '${_pointsUnit(kPredictionChampionTotalPoints)} no campeão',
        detail:
            'Acertar a grande final vale $kPredictionMatchPickPoints '
            'do jogo mais $kPredictionChampionBonusPoints de bônus.',
      ),
      const SizedBox(height: AppSpacing.sm),
      const ColoredBox(
        color: RankingPalette.hairline,
        child: SizedBox(height: 1),
      ),
      const SizedBox(height: AppSpacing.lg),
      const _Paragraph(
        lead: 'Empate em pontos.',
        text: 'Fica na frente quem enviou mais palpites.',
      ),
      const SizedBox(height: AppSpacing.md),
      const _Paragraph(
        lead: 'Até quando palpitar.',
        text: 'O palpite trava quando a partida começa.',
      ),
    ],
  );
}

/// Quanto vale um acerto: o número grande e, ao lado, o que ele paga.
class _PointsRule extends StatelessWidget {
  const _PointsRule({
    required this.points,
    required this.title,
    required this.detail,
  });

  static const double _numberSize = 48;

  final int points;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$points $title. $detail',
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        spacing: AppSpacing.lg,
        children: [
          _number(),
          Expanded(child: _texts()),
        ],
      ),
    ),
  );

  Widget _number() => SizedBox(
    width: _numberSize,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '$points',
        style: AppTypography.mono(
          fontSize: _numberSize,
          color: RankingPalette.ink,
          height: 1,
          letterSpacing: -2,
        ),
      ),
    ),
  );

  Widget _texts() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      Text(
        title,
        style: AppTypography.soraRegular(
          fontSize: 16,
          color: RankingPalette.ink,
          height: 22 / 16,
          letterSpacing: -0.3,
        ),
      ),
      Text(detail, style: _bodyStyle(lineHeight: 20)),
    ],
  );
}

/// Regra em texto corrido, com o começo em negrito.
class _Paragraph extends StatelessWidget {
  const _Paragraph({required this.lead, required this.text});

  final String lead;
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Text.rich(
      TextSpan(
        style: _bodyStyle(lineHeight: 22),
        children: [
          TextSpan(
            text: lead,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: RankingPalette.ink,
            ),
          ),
          TextSpan(text: ' $text'),
        ],
      ),
    ),
  );
}

const double _bodySize = 14;

TextStyle _bodyStyle({required double lineHeight}) => AppTypography.soraRegular(
  fontSize: _bodySize,
  fontWeight: FontWeight.w500,
  color: RankingPalette.softInk,
  height: lineHeight / _bodySize,
  letterSpacing: -0.1,
);
