import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/domain/agenda/class_story.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/not_going_note.dart';
import 'not_going_glyph.dart';
import 'not_going_look.dart';
import 'not_going_motion.dart';

/// Para quem vai o recado (ou de que aula se sai), com a alça da folha e o botão de fechar.
class NotGoingHeader extends StatelessWidget {
  const NotGoingHeader({
    super.key,
    required this.note,
    required this.teacherName,
    required this.onClose,
  });

  final NotGoingNote note;
  final String teacherName;

  /// `null` enquanto o aviso está a caminho.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 5,
          margin: const EdgeInsets.only(top: 9, bottom: 18),
          decoration: BoxDecoration(
            color: colors.onSurface.withValues(alpha: 0.36),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            NotGoingLook.margin,
            0,
            NotGoingLook.margin,
            8,
          ),
          child: Row(
            children: [
              if (note.goesToTeacher) ...[
                _TeacherDisc(name: teacherName, isDelivered: note.isSent),
                const SizedBox(width: 12),
              ],
              Expanded(child: _titles(colors)),
              const SizedBox(width: 12),
              _CloseButton(onTap: onClose),
            ],
          ),
        ),
      ],
    );
  }

  Widget _titles(AppThemeColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(
          note.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ClassTicketText.sora(
            18,
            color: colors.onSurface,
            spacing: -0.5,
            line: 24,
          ),
        ),
      ),
      Text(
        note.subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: ClassTicketText.sora(
          13,
          weight: FontWeight.w500,
          color: NotGoingLook.support(colors),
          spacing: -0.1,
          line: 20,
        ),
      ),
    ],
  );
}

class _TeacherDisc extends StatelessWidget {
  const _TeacherDisc({required this.name, required this.isDelivered});

  final String name;
  final bool isDelivered;

  static const double _size = ClassTicketLook.minTarget;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ExcludeSemantics(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            foregroundPainter: NotGoingLook.edge(
              colors,
              radius: _size / 2,
              top: 0.24,
            ),
            child: Container(
              width: _size,
              height: _size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: NotGoingLook.down(NotGoingLook.disc(colors)),
              ),
              child: name.trim().isEmpty
                  ? NotGoingIcon(
                      NotGoingGlyph.person,
                      size: 22,
                      color: colors.onSurface,
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        classStoryInitials(name),
                        style: ClassTicketText.sora(
                          14,
                          color: colors.onSurface,
                          spacing: -0.2,
                        ),
                      ),
                    ),
            ),
          ),
          if (isDelivered)
            const Positioned(
              right: -8.5,
              bottom: -8.5,
              child: _DeliveredBadge(),
            ),
        ],
      ),
    );
  }
}

class _DeliveredBadge extends StatelessWidget {
  const _DeliveredBadge();

  @override
  Widget build(BuildContext context) => NotGoingEntrance.rise(
    delay: const Duration(milliseconds: 160),
    child: Container(
      width: 23,
      height: 23,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.win,
        border: Border.all(
          color: NotGoingLook.sheet(context.themeColors).first,
          width: 2.5,
        ),
      ),
      child: const NotGoingIcon(
        NotGoingGlyph.check,
        size: 12,
        color: NotGoingLook.ink,
        stroke: 4,
      ),
    ),
  );
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback? onTap;

  static const _label = 'Fechar';
  static const double _size = ClassTicketLook.minTarget;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final face = CustomPaint(
      foregroundPainter: NotGoingLook.edge(colors, radius: _size / 2),
      child: Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.isDark
              ? AppColors.white.withValues(alpha: 0.09)
              : colors.surfaceCard,
        ),
        child: NotGoingIcon(
          NotGoingGlyph.close,
          size: 20,
          color: colors.onSurface.withValues(alpha: onTap == null ? 0.4 : 1),
        ),
      ),
    );
    final tap = onTap;
    if (tap == null) {
      return Semantics(
        button: true,
        enabled: false,
        label: _label,
        child: face,
      );
    }
    return SumulaPressable(
      key: const Key('training-not-going-close'),
      label: _label,
      onTap: tap,
      child: face,
    );
  }
}
