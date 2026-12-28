import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../professor_mode/domain/professor_lesson_plans.dart';
import 'class_ticket_look.dart';

/// Duração do plano: a informada ou a soma dos blocos.
int lessonPlanMinutes(LessonPlanView view) =>
    view.durationMin > 0 ? view.durationMin : view.totalMinutes;

/// A prévia do plano no verso do bilhete: o que é a aula, o foco do atleta e
/// como o tempo se divide.
class ClassTicketPlan extends StatelessWidget {
  const ClassTicketPlan({super.key, required this.view});

  final LessonPlanView view;

  /// Quantas linhas cabem no bilhete; o resto está na tela do plano.
  static const int _maxRows = 4;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final focus = view.myFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._headline(colors),
        if (focus != null) ...[const SizedBox(height: 12), _Focus(text: focus)],
        if (view.blocks.isNotEmpty) ...[
          const SizedBox(height: 16),
          _inset(
            LessonMinutesBar(
              blocks: view.blocks,
              height: 34,
              showsMinutes: true,
            ),
          ),
          const SizedBox(height: 10),
          for (final row in _rows(colors)) _inset(row),
        ],
      ],
    );
  }

  /// O que é a aula e o que ela busca.
  List<Widget> _headline(AppThemeColors colors) {
    final objective = view.objective;
    return [
      _inset(
        Text(
          view.lessonTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ClassTicketText.sora(
            25,
            weight: FontWeight.w800,
            color: colors.onSurface,
            spacing: -0.9,
            line: 30,
          ),
        ),
      ),
      if (objective.isNotEmpty) ...[
        const SizedBox(height: 4),
        _inset(
          Text(
            objective,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: ClassTicketText.sora(
              13,
              weight: FontWeight.w500,
              color: ClassTicketLook.support(colors),
              spacing: -0.1,
              line: 19,
            ),
          ),
        ),
      ],
    ];
  }

  /// O texto entra; o cartão do foco vai até a borda do conteúdo.
  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: ClassTicketLook.backTextInset,
    ),
    child: child,
  );

  List<Widget> _rows(AppThemeColors colors) {
    final blocks = view.blocks;
    final shown = blocks.length > _maxRows ? _maxRows - 1 : blocks.length;
    final hidden = blocks.length - shown;
    return [
      for (final block in blocks.take(shown)) _BlockRow(block: block),
      if (hidden > 0)
        Padding(
          padding: const EdgeInsets.only(left: 17),
          child: Text(
            'e mais $hidden blocos',
            style: ClassTicketText.sora(
              12,
              weight: FontWeight.w500,
              color: ClassTicketLook.quiet(colors),
              line: 24,
            ),
          ),
        ),
    ];
  }
}

/// "SEU FOCO", o recado do professor só para este atleta.
class _Focus extends StatelessWidget {
  const _Focus({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
    decoration: BoxDecoration(
      color: AppColors.brand,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SEU FOCO',
          style: ClassTicketText.mono(
            10.5,
            color: ClassTicketLook.onTone,
            line: 16,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          text,
          style: ClassTicketText.sora(
            16,
            color: ClassTicketLook.onTone,
            spacing: -0.4,
            line: 21,
          ),
        ),
      ],
    ),
  );
}

/// O tempo da aula em faixas proporcionais, na cor de cada categoria.
class LessonMinutesBar extends StatelessWidget {
  const LessonMinutesBar({
    super.key,
    required this.blocks,
    required this.height,
    this.showsMinutes = false,
  });

  final List<LessonPlanViewBlock> blocks;
  final double height;
  final bool showsMinutes;

  static const double _gap = 3;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, block) in blocks.indexed) ...[
            if (i > 0) const SizedBox(width: _gap),
            Expanded(
              flex: block.minutes < 1 ? 1 : block.minutes,
              child: _slice(block),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _slice(LessonPlanViewBlock block) => Container(
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 2),
    decoration: BoxDecoration(
      color: Color(block.category.argb),
      borderRadius: BorderRadius.circular(showsMinutes ? 8 : 4),
    ),
    child: showsMinutes
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${block.minutes}′',
              style: ClassTicketText.sora(
                14,
                weight: FontWeight.w800,
                color: ClassTicketLook.onTone,
                spacing: -0.3,
              ),
            ),
          )
        : null,
  );
}

class _BlockRow extends StatelessWidget {
  const _BlockRow({required this.block});

  final LessonPlanViewBlock block;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return MergeSemantics(
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Color(block.category.argb),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              block.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              semanticsLabel: '${block.name}, ${block.minutes} minutos',
              style: ClassTicketText.sora(
                13,
                weight: FontWeight.w600,
                color: colors.onSurface,
                spacing: -0.2,
                line: 24,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            block.category.label,
            style: ClassTicketText.sora(
              12,
              weight: FontWeight.w500,
              color: ClassTicketLook.quiet(colors),
            ),
          ),
        ],
      ),
    );
  }
}
