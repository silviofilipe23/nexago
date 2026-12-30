import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/evolution_pile.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_avatar.dart';
import 'evolution_glyph.dart';
import 'evolution_look.dart';
import 'evolution_metrics.dart';
import 'evolution_phrase.dart';
import 'evolution_steps.dart';

/// A frente de uma carta: o foco ou o fundamento, a nota em corpo de cartaz,
/// quanto mudou e a escada dos meses.
class EvolutionCardFront extends StatelessWidget {
  const EvolutionCardFront({
    super.key,
    required this.card,
    required this.group,
    required this.evaluation,
    required this.metrics,
    required this.isFront,
    required this.openness,
    required this.isOpen,
    required this.step,
    required this.onToggle,
    required this.onStep,
    required this.onNext,
  });

  final EvolutionCard card;
  final EvolutionGroup group;
  final ProfessorEvaluation evaluation;
  final EvolutionPileMetrics metrics;

  /// A carta de baixo também se desenha: ela aparece durante o arrasto.
  final bool isFront;

  /// Quanto já abriu, de 0 a 1.
  final double openness;
  final bool isOpen;

  /// O mês escolhido na escada; `null` = o da pilha.
  final int? step;
  final VoidCallback onToggle;
  final ValueChanged<int> onStep;

  /// `null` quando não há outra carta.
  final VoidCallback? onNext;

  static const double _controls = 44;
  static const double _controlsEdge = 12;

  @override
  Widget build(BuildContext context) {
    final material = EvolutionMaterial.of(card.tone);
    final last = card.points.length - 1;
    final at = isOpen ? (step ?? last).clamp(0, last < 0 ? 0 : last) : last;
    final face = evolutionCardFace(
      card,
      group: group,
      evaluation: evaluation,
      step: at,
    );
    final layout = _layout(face);
    return Stack(
      children: [
        if (!card.isLoose)
          Positioned.fill(
            child: EvolutionSteps(
              card: card,
              layout: layout,
              material: material,
              selected: at,
              focusMonths: _focusMonths(),
              ratio: metrics.ratio,
              onStep: isOpen ? onStep : null,
            ),
          ),
        // Uma frase só para o leitor de tela, no lugar dos textos soltos.
        Positioned.fill(
          child: IgnorePointer(
            child: Semantics(
              container: true,
              label: _spoken(face),
              excludeSemantics: true,
              child: Stack(children: _texts(material, face, layout)),
            ),
          ),
        ),
        Positioned(
          right: _controlsEdge,
          top: _controlsEdge,
          child: _controlsPill(material),
        ),
      ],
    );
  }

  EvolutionCardLayout _layout(EvolutionCardFace face) {
    EvolutionCardLayout at({required bool isOpen}) => EvolutionCardLayout.of(
      width: metrics.width,
      height: isOpen ? metrics.openCard : metrics.card,
      isOpen: isOpen,
      ratio: metrics.ratio,
      points: card.points,
      isWide: (face.score ?? 0) >= 10,
    );
    return EvolutionCardLayout.lerp(
      at(isOpen: false),
      at(isOpen: true),
      openness,
    );
  }

  Set<int> _focusMonths() => {
    for (final (i, p) in card.points.indexed)
      if (evolutionFocusFor(
        group.of(p.period)?.focus ?? const [],
        card.name,
      ).isNotEmpty)
        i,
  };

  String _spoken(EvolutionCardFace face) {
    final score = face.score;
    final delta = face.delta;
    return [
      '${face.label}. ${face.title}',
      if (score == null)
        'Foco geral, sem nota'
      else
        [
          card.name,
          'nota ${evolutionScoreLabel(score)}',
          if (delta != null) evolutionDeltaSpoken(delta),
        ].join(', '),
    ].join('. ');
  }

  List<Widget> _texts(
    EvolutionMaterial material,
    EvolutionCardFace face,
    EvolutionCardLayout layout,
  ) {
    final score = face.score;
    final right = _controls + _controlsEdge * 2;
    return [
      Positioned(
        left: EvolutionLook.inset,
        top: 16,
        right: right,
        child: _label(material, face),
      ),
      Positioned(
        left: EvolutionLook.inset,
        top: layout.titleTop,
        child: EvolutionPhrase(
          face.title,
          width: metrics.width - EvolutionLook.inset - right,
          height: card.isLoose
              ? metrics.card - layout.titleTop - 80 * metrics.ratio
              : layout.titleHeight,
          color: material.ink,
          isTall: card.isLoose,
        ),
      ),
      if (score == null)
        Positioned(
          left: EvolutionLook.inset,
          right: EvolutionLook.inset,
          bottom: 20 + (metrics.openCard - metrics.card) * openness,
          child: _teacher(material),
        )
      else ...[
        Positioned(
          left: EvolutionLook.inset - 4,
          top: layout.numberTop,
          child: Text(
            evolutionScoreLabel(score),
            key: ValueKey('evolution-score-${card.id}'),
            textScaler: TextScaler.noScaling,
            softWrap: false,
            style: EvolutionLook.poster(layout.numberSize, material.ink),
          ),
        ),
        Positioned(
          left: layout.sideLeft,
          top: layout.sideTop,
          width:
              metrics.width -
              layout.sideLeft -
              // Na carta baixa, o nome fica na altura dos botões.
              (layout.sideTop < 104 ? right : EvolutionLook.inset),
          child: _change(material, face),
        ),
      ],
    ];
  }

  Widget _label(EvolutionMaterial material, EvolutionCardFace face) => Row(
    children: [
      if (face.isFocus) ...[
        EvolutionFlag(
          size: 16,
          fill: EvolutionMaterial.of(EvolutionTone.focus).line,
          stroke: material.ink,
        ),
        const SizedBox(width: 8),
      ],
      Flexible(
        child: _fit(
          Text(
            face.label,
            style: ClassTicketText.sora(
              13,
              color: material.soft,
              spacing: -0.1,
              line: 16,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _change(EvolutionMaterial material, EvolutionCardFace face) {
    final delta = face.delta;
    final color = material.change(delta);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sem foco, o nome já é o título.
        if (face.title != card.name)
          _fit(
            Text(
              card.name,
              style: ClassTicketText.sora(
                17,
                weight: FontWeight.w800,
                color: material.ink,
                spacing: -0.5,
                line: 20,
              ),
            ),
          ),
        _fit(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (delta != null) ...[
                if (delta != 0) ...[
                  EvolutionArrow(isUp: delta > 0, size: 11, color: color),
                  const SizedBox(width: 4),
                ],
                Text(
                  evolutionDeltaLabel(delta),
                  style: ClassTicketText.sora(
                    14,
                    weight: FontWeight.w800,
                    color: color,
                    line: 20,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                face.since,
                style: ClassTicketText.sora(
                  12,
                  weight: FontWeight.w600,
                  color: material.soft,
                  line: 20,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _teacher(EvolutionMaterial material) => Row(
    children: [
      EvolutionAvatar(
        evaluation.professorName,
        size: 44,
        fill: EvolutionLook.ink,
        ink: const Color(0xFFF5F5F7),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              evaluation.professorName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ClassTicketText.sora(
                15,
                weight: FontWeight.w800,
                color: material.ink,
                spacing: -0.3,
                line: 20,
              ),
            ),
            Text(
              'Foco geral, sem nota',
              style: ClassTicketText.sora(
                13,
                weight: FontWeight.w500,
                color: material.soft,
                line: 18,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _controlsPill(EvolutionMaterial material) {
    final next = onNext;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: material.button,
        borderRadius: BorderRadius.circular(_controls / 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _control(
            isFront ? const Key('evolution-toggle') : null,
            isOpen
                ? 'Recolher carta'
                : card.isLoose
                ? 'Abrir comentário do professor'
                : 'Abrir histórico de ${card.name}',
            EvolutionIcon(
              isOpen ? EvolutionGlyph.up : EvolutionGlyph.down,
              size: 22,
              stroke: 2.4,
              color: material.ink,
            ),
            onToggle,
          ),
          if (next != null && !isOpen) ...[
            const SizedBox(height: 4),
            _control(
              isFront ? const Key('evolution-next') : null,
              'Próxima carta, passar esta para o fim da pilha',
              EvolutionIcon(
                EvolutionGlyph.pile,
                size: 24,
                stroke: 2,
                color: material.ink,
              ),
              next,
            ),
          ],
        ],
      ),
    );
  }

  static Widget _control(
    Key? key,
    String label,
    Widget icon,
    VoidCallback onTap,
  ) => SumulaPressable(
    inkKey: key,
    label: label,
    onTap: onTap,
    child: SizedBox.square(
      dimension: _controls,
      child: Center(child: icon),
    ),
  );

  static Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );
}
