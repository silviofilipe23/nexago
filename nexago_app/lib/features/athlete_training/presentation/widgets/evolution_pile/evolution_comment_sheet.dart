import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_button.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_glyph.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/evolution_pile.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_avatar.dart';
import 'evolution_band.dart';
import 'evolution_glyph.dart';
import 'evolution_look.dart';

/// A avaliação aberta no lugar dela: o comentário inteiro, os focos do
/// próximo mês e o nível sugerido. Cresce com o texto e rola quando não cabe.
class EvolutionCommentSheet extends StatelessWidget {
  const EvolutionCommentSheet({
    super.key,
    required this.evaluation,
    required this.delta,
    required this.cards,
    required this.onClose,
    required this.onFocus,
  });

  final ProfessorEvaluation evaluation;
  final double? delta;
  final List<EvolutionCard> cards;
  final VoidCallback onClose;

  /// Traz a carta do foco para a frente.
  final ValueChanged<EvolutionCard> onFocus;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final e = evaluation;
    final level = kEvaluationLevels[e.suggestedLevel];
    return Container(
      key: const Key('evolution-comment'),
      clipBehavior: Clip.antiAlias,
      decoration: EvolutionLook.surface(colors),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: EvolutionLook.band,
            child: Padding(
              padding: const EdgeInsets.only(left: 16, right: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  EvolutionOverall(evaluation: e, delta: delta),
                  ClassTicketIconButton(
                    label: 'Fechar comentário',
                    glyph: ClassTicketGlyph.close,
                    size: EvolutionLook.minTarget,
                    radius: EvolutionLook.minTarget / 2,
                    stroke: 2.4,
                    onTap: onClose,
                  ),
                ],
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _teacher(colors),
                  if (e.comment.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    SelectableText(
                      e.comment,
                      style: ClassTicketText.sora(
                        17,
                        weight: FontWeight.w500,
                        color: colors.onSurface,
                        spacing: -0.3,
                        line: 26,
                      ),
                    ),
                  ],
                  if (e.focus.isNotEmpty) ..._focuses(colors),
                  if (level != null) ...[
                    const SizedBox(height: 16),
                    _level(colors, level),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _teacher(AppThemeColors colors) {
    final e = evaluation;
    return Row(
      children: [
        EvolutionAvatar(
          e.professorName,
          size: 44,
          fill: colors.onSurface,
          ink: colors.canvas,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e.professorName,
                style: ClassTicketText.sora(
                  16,
                  weight: FontWeight.w800,
                  color: colors.onSurface,
                  spacing: -0.4,
                  line: 20,
                ),
              ),
              Text(
                '${evaluationSportLabel(e.sport)} · '
                '${evolutionMonthName(e.period).toLowerCase()} de '
                '${e.period.split('-').first}',
                style: ClassTicketText.sora(
                  12,
                  weight: FontWeight.w500,
                  color: EvolutionLook.support(colors),
                  line: 16,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _focuses(AppThemeColors colors) => [
    const SizedBox(height: 24),
    Semantics(
      header: true,
      child: Text(
        'Foco do próximo mês',
        style: ClassTicketText.sora(
          13,
          color: EvolutionLook.support(colors),
          line: 16,
        ),
      ),
    ),
    const SizedBox(height: 8),
    for (final (i, focus) in evaluation.focus.indexed) ...[
      if (i > 0) const SizedBox(height: 4),
      if (cards.where((c) => c.focuses.contains(focus)).firstOrNull
          case final card?)
        _focus(i, focus, card),
    ],
  ];

  Widget _focus(int index, String text, EvolutionCard card) {
    final material = EvolutionMaterial.of(EvolutionTone.focus);
    final score = card.score;
    return SumulaPressable(
      inkKey: Key('evolution-focus-$index'),
      label: [
        text,
        if (score != null) '${card.name}, nota ${evolutionScoreLabel(score)}',
        'Ver a carta',
      ].join('. '),
      radius: 16,
      onTap: () => onFocus(card),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: material.fill,
          ),
          border: Border.all(color: material.button),
        ),
        child: Row(
          children: [
            EvolutionFlag(size: 16, fill: material.line, stroke: material.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: ClassTicketText.sora(
                  14,
                  color: material.ink,
                  spacing: -0.3,
                  line: 18,
                ),
              ),
            ),
            if (score != null) ...[
              const SizedBox(width: 12),
              Text(
                evolutionScoreLabel(score),
                style: ClassTicketText.sora(
                  16,
                  weight: FontWeight.w800,
                  color: material.ink,
                  spacing: -0.6,
                ),
              ),
            ],
            const SizedBox(width: 12),
            EvolutionIcon(
              EvolutionGlyph.right,
              size: 14,
              stroke: 3,
              color: material.ink,
            ),
          ],
        ),
      ),
    );
  }

  Widget _level(AppThemeColors colors, String level) => MergeSemantics(
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Text(
          'Nível sugerido',
          style: ClassTicketText.sora(
            13,
            weight: FontWeight.w600,
            color: EvolutionLook.support(colors),
          ),
        ),
        Text(
          level,
          key: const Key('evolution-level'),
          style: ClassTicketText.sora(
            18,
            weight: FontWeight.w800,
            color: colors.isDark ? const Color(0xFF6CB8FF) : colors.invite,
            spacing: -0.5,
          ),
        ),
      ],
    ),
  );
}
