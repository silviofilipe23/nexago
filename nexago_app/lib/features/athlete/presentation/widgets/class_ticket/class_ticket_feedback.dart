import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../domain/agenda/class_ticket_models.dart';
import 'class_ticket_look.dart';
import 'class_ticket_people.dart';
import 'class_ticket_plan.dart';

/// O verso depois da aula: o recado do professor, a tarefa e, em uma linha, o
/// que foi a aula.
class ClassTicketFeedback extends StatelessWidget {
  const ClassTicketFeedback({
    super.key,
    required this.back,
    required this.teacherName,
  });

  final ClassTicketBack back;
  final String teacherName;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final feedback = back.feedback;
    if (feedback == null) return const SizedBox.shrink();
    final homework = feedback.homework;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ClassTicketLook.backTextInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _author(colors),
              const SizedBox(height: 14),
              Text(
                feedback.text,
                style: ClassTicketText.sora(
                  17,
                  weight: FontWeight.w600,
                  color: colors.onSurface,
                  spacing: -0.4,
                  line: 25,
                ),
              ),
            ],
          ),
        ),
        if (homework != null) ...[
          const SizedBox(height: 16),
          _Homework(homework: homework),
        ],
        if (back.showsPlan) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ClassTicketLook.backTextInset,
            ),
            child: _LessonLine(view: back.view),
          ),
        ],
      ],
    );
  }

  Widget _author(AppThemeColors colors) {
    final own = teacherName.trim();
    final name = own.isEmpty ? back.view.professorName : own;
    final ago = back.feedbackAgo;
    return Row(
      children: [
        ClassTicketAvatar.initials(name),
        const SizedBox(width: 10),
        Expanded(
          child: ClassTicketPair(title: name, subtitle: ago ?? 'Professor'),
        ),
      ],
    );
  }
}

class _Homework extends StatelessWidget {
  const _Homework({required this.homework});

  final LessonHomework homework;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final LessonHomework(:sets, :daysTarget, :detail) = homework;
    return Container(
      padding: const EdgeInsets.fromLTRB(12.5, 10.5, 12.5, 11.5),
      decoration: _paper(colors),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TAREFA PARA CASA',
            style: ClassTicketText.mono(
              10.5,
              color: colors.isDark
                  ? const Color(0xFFFF9A66)
                  : ClassTicketLook.accent(colors),
              line: 16,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            homework.name,
            style: ClassTicketText.sora(
              18,
              weight: FontWeight.w800,
              color: colors.onSurface,
              spacing: -0.5,
              line: 24,
            ),
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              detail,
              style: ClassTicketText.sora(
                13,
                weight: FontWeight.w600,
                color: colors.onSurface,
                spacing: -0.1,
                line: 19,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${_count(sets, 'série')} · ${_count(daysTarget, 'dia')}',
            style: ClassTicketText.sora(
              13,
              weight: FontWeight.w800,
              color: colors.onSurface,
              spacing: -0.2,
              line: 19,
            ),
          ),
        ],
      ),
    );
  }

  static BoxDecoration _paper(AppThemeColors colors) => BoxDecoration(
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: AppColors.brand.withValues(alpha: 0.85),
      width: 1.5,
    ),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        AppColors.brand.withValues(alpha: colors.isDark ? 0.30 : 0.14),
        AppColors.brand.withValues(alpha: colors.isDark ? 0.14 : 0.06),
      ],
    ),
  );

  static String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';
}

class _LessonLine extends StatelessWidget {
  const _LessonLine({required this.view});

  final LessonPlanView view;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                view.lessonTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ClassTicketText.sora(
                  13.5,
                  color: colors.onSurface,
                  spacing: -0.3,
                  line: 20,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${lessonPlanMinutes(view)}′',
              style: ClassTicketText.sora(
                12,
                weight: FontWeight.w500,
                color: ClassTicketLook.quiet(colors),
              ),
            ),
          ],
        ),
        if (view.blocks.isNotEmpty) ...[
          const SizedBox(height: 8),
          LessonMinutesBar(blocks: view.blocks, height: 10),
        ],
      ],
    );
  }
}
