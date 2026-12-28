import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../class_directory/presentation/widgets/palco/palco_look.dart';
import '../../../domain/agenda/class_agenda_entry.dart';
import '../../../domain/agenda/class_story.dart' show classStoryInitials;
import '../../jogar/widgets/jogar_look.dart';
import 'class_ticket_glyph.dart';
import 'class_ticket_look.dart';

/// Quem dá a aula e onde: lado a lado, com um fio no meio. Com a fonte do
/// sistema muito grande, um embaixo do outro. Sem professor, só o lugar.
class ClassTicketPeople extends StatelessWidget {
  const ClassTicketPeople({super.key, required this.entry});

  final ClassAgendaEntry entry;

  static const double _dividerHeight = 32;

  static Widget _person(String teacher) => Row(
    children: [
      ClassTicketAvatar.initials(teacher),
      const SizedBox(width: 10),
      Expanded(
        child: ClassTicketPair(title: teacher, subtitle: 'Professor'),
      ),
      const SizedBox(width: 8),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final teacher = entry.teacherName.trim();
    final place = ClassTicketPair(
      title: entry.arenaName,
      subtitle: entry.courtName,
    );
    if (teacher.isEmpty) {
      return Row(
        children: [
          ClassTicketAvatar(
            child: ClassTicketIcon(
              ClassTicketGlyph.pin,
              size: 20,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: place),
        ],
      );
    }
    final person = _person(teacher);
    if (ClassTicketLook.isLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [person, const SizedBox(height: 10), place],
      );
    }
    return Row(
      children: [
        Expanded(flex: 13, child: person),
        Container(
          width: 1,
          height: _dividerHeight,
          margin: const EdgeInsets.only(right: 18),
          color: PalcoLook.divider(colors),
        ),
        Expanded(flex: 11, child: place),
      ],
    );
  }
}

/// Nome e, embaixo, o que ele é.
class ClassTicketPair extends StatelessWidget {
  const ClassTicketPair({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ClassTicketText.sora(
            14,
            color: colors.onSurface,
            spacing: -0.3,
            line: 20,
          ),
        ),
        if (subtitle.trim().isNotEmpty)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ClassTicketText.sora(
              12,
              weight: FontWeight.w500,
              color: ClassTicketLook.quiet(colors),
              line: 18,
            ),
          ),
      ],
    );
  }
}

/// O disco do professor, com as iniciais.
class ClassTicketAvatar extends StatelessWidget {
  const ClassTicketAvatar({super.key, required this.child});

  ClassTicketAvatar.initials(String name, {super.key})
    : child = _Initials(classStoryInitials(name));

  final Widget child;

  static const double _size = 40;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      foregroundPainter: JogarEdgeLight(
        radius: BorderRadius.circular(_size / 2),
        top: AppColors.white.withValues(alpha: colors.isDark ? 0.24 : 0),
        bottom: AppColors.white.withValues(alpha: 0),
        reach: _size / 2,
      ),
      child: Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: PalcoLook.portrait(colors),
          ),
        ),
        child: child,
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      style: ClassTicketText.sora(13, color: context.themeColors.onSurface),
    ),
  );
}
