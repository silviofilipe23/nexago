import 'package:flutter/material.dart';

import '../../../../arena/domain/aulas/arena_class_logic.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_glyph.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';

/// Quem dá a aula e onde; o que o servidor não disse não aparece.
class MakeupPeople extends StatelessWidget {
  const MakeupPeople({
    super.key,
    required this.lesson,
    required this.arenaName,
    required this.palette,
  });

  final ClassMakeupOption lesson;
  final String arenaName;
  final MakeupPalette palette;

  static const double _ruleGap = 16;

  /// Até onde a quadra pode apertar o professor.
  static const double _placeShare = 0.4;

  @override
  Widget build(BuildContext context) {
    final teacher = lesson.teacherName.isEmpty ? null : _teacher();
    final place = lesson.courtName.isEmpty
        ? _pair(arenaName, null)
        : _pair(lesson.courtName, arenaName);
    if (teacher == null) return place;
    if (MakeupTextMetrics.of(context).isLarge) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: MakeupTextMetrics.peopleGap,
        children: [teacher, place],
      );
    }
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Flexible(child: teacher),
          Container(
            width: 1,
            height: 30,
            margin: const EdgeInsets.symmetric(horizontal: _ruleGap),
            color: palette.rule,
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * _placeShare),
            child: place,
          ),
        ],
      ),
    );
  }

  Widget _teacher() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: MakeupTextMetrics.discSize,
        height: MakeupTextMetrics.discSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: palette.disc),
        child: Text(
          arenaClassInitials(lesson.teacherName),
          textScaler: TextScaler.noScaling,
          style: ClassTicketText.sora(
            12,
            color: MakeupLook.onPin,
          ).copyWith(fontSize: 12),
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: _pair(
          lesson.teacherName,
          lesson.sameTeacher ? 'seu professor' : 'dá a aula',
          isChecked: lesson.sameTeacher,
        ),
      ),
    ],
  );

  Widget _pair(String title, String? detail, {bool isChecked = false}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ClassTicketText.sora(14, color: palette.ink, line: 18),
          ),
          if (detail != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isChecked) ...[
                  ClassTicketIcon(
                    ClassTicketGlyph.check,
                    size: 12,
                    color: palette.support,
                    stroke: 3.4,
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ClassTicketText.sora(
                      12,
                      weight: isChecked ? FontWeight.w600 : FontWeight.w500,
                      color: palette.support,
                      line: 16,
                    ),
                  ),
                ),
              ],
            ),
        ],
      );
}
