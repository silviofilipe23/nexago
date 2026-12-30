import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/evolution_pile.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_avatar.dart';
import 'evolution_glyph.dart';
import 'evolution_look.dart';

/// A avaliação do mês, atrás da pilha: a nota geral e o começo do que o
/// professor escreveu. Arrastar para os lados troca o mês.
class EvolutionBand extends StatefulWidget {
  const EvolutionBand({
    super.key,
    required this.evaluation,
    required this.delta,
    required this.onOpen,
    required this.onMonth,
  });

  final ProfessorEvaluation evaluation;
  final double? delta;
  final VoidCallback onOpen;

  /// −1 = o mês anterior; 1 = o próximo.
  final ValueChanged<int> onMonth;

  static const double height = EvolutionLook.band + EvolutionLook.bandTuck;

  @override
  State<EvolutionBand> createState() => _EvolutionBandState();
}

class _EvolutionBandState extends State<EvolutionBand> {
  static const double _turnAt = 48;
  static const double _yield = 0.5;

  double _pull = 0;
  bool _isPulling = false;

  void _release() {
    final pull = _pull;
    setState(() {
      _pull = 0;
      _isPulling = false;
    });
    if (pull.abs() > _turnAt) widget.onMonth(pull < 0 ? 1 : -1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragUpdate: (d) => setState(() {
        _pull += d.delta.dx;
        _isPulling = true;
      }),
      onHorizontalDragEnd: (_) => _release(),
      onHorizontalDragCancel: () => setState(() {
        _pull = 0;
        _isPulling = false;
      }),
      child: Container(
        height: EvolutionBand.height,
        clipBehavior: Clip.antiAlias,
        decoration: EvolutionLook.surface(colors),
        alignment: Alignment.topCenter,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _pull * _yield),
          duration: _isPulling
              ? Duration.zero
              : EvolutionLook.motion(context, EvolutionLook.sheet),
          curve: EvolutionLook.curve,
          builder: (_, x, child) =>
              Transform.translate(offset: Offset(x, 0), child: child),
          child: SizedBox(
            height: EvolutionLook.band,
            child: Padding(
              padding: const EdgeInsets.only(left: 16, right: 6),
              child: Row(
                children: [
                  EvolutionOverall(
                    evaluation: widget.evaluation,
                    delta: widget.delta,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Bubble(
                      evaluation: widget.evaluation,
                      onOpen: widget.onOpen,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A nota geral do mês e quanto mudou.
class EvolutionOverall extends StatelessWidget {
  const EvolutionOverall({
    super.key,
    required this.evaluation,
    required this.delta,
  });

  final ProfessorEvaluation evaluation;
  final double? delta;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final delta = this.delta;
    final score = evolutionScoreLabel(evaluation.overall);
    final color = EvolutionLook.change(colors, delta);
    return Semantics(
      container: true,
      label:
          'Nota geral $score, '
          '${delta == null ? 'primeira avaliação' : evolutionDeltaSpoken(delta)}',
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: EvolutionLook.maxCardText,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              score,
              key: const Key('evolution-overall'),
              textScaler: TextScaler.noScaling,
              style: EvolutionLook.poster(
                42,
                colors.onSurface,
              ).copyWith(letterSpacing: -3),
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (delta != null && delta != 0) ...[
                      EvolutionArrow(isUp: delta > 0, size: 10, color: color),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      delta == null ? 'Primeira' : evolutionDeltaLabel(delta),
                      key: const Key('evolution-overall-delta'),
                      style: ClassTicketText.sora(
                        14,
                        weight: FontWeight.w800,
                        color: color,
                        line: 18,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Nota geral',
                  style: ClassTicketText.sora(
                    11,
                    weight: FontWeight.w600,
                    color: EvolutionLook.support(colors),
                    line: 16,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// O começo do comentário, num balão do professor. Tocar abre o resto.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.evaluation, required this.onOpen});

  final ProfessorEvaluation evaluation;
  final VoidCallback onOpen;

  static const double _avatar = 30;

  /// Mais estreito que isto, o texto fica com o lugar das iniciais.
  static const double _avatarFrom = 160;

  /// A largura média de uma letra, em corpos.
  static const double _letter = 0.52;
  static const String _more = ' ler tudo';

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final e = evaluation;
    final style = ClassTicketText.sora(
      12,
      weight: FontWeight.w500,
      color: colors.onSurface,
      spacing: -0.2,
      line: 16,
    );
    return SumulaPressable(
      inkKey: const Key('evolution-comment-open'),
      label: e.comment.isEmpty
          ? 'Avaliação de ${e.professorName}. Abrir'
          : 'Comentário de ${e.professorName}: ${e.comment} Abrir com os focos',
      radius: 18,
      onTap: onOpen,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: EvolutionLook.wash(colors),
          borderRadius: const BorderRadius.all(
            Radius.circular(18),
          ).copyWith(bottomLeft: const Radius.circular(6)),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final hasAvatar = box.maxWidth > _avatarFrom;
            final room = box.maxWidth - (hasAvatar ? _avatar + 8 : 0);
            final size = MediaQuery.textScalerOf(
              context,
            ).scale(style.fontSize!);
            final fits = (room / (size * _letter) * 2).floor() - _more.length;
            final preview = e.comment.isEmpty
                ? e.professorName
                : evolutionCommentPreview(e.comment, fits < 8 ? 8 : fits);
            return Row(
              children: [
                if (hasAvatar) ...[
                  EvolutionAvatar(
                    e.professorName,
                    size: _avatar,
                    fill: colors.onSurface,
                    ink: colors.canvas,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: preview,
                      children: [
                        if (preview.endsWith('…'))
                          TextSpan(
                            text: _more,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: ClassTicketLook.accent(colors),
                            ),
                          ),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
