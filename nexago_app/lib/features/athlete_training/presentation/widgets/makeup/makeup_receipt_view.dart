import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_button.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_glyph.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/makeup_stack.dart';
import '../not_going/not_going_look.dart';
import '../not_going/not_going_motion.dart';
import 'makeup_button.dart';
import 'makeup_card.dart';
import 'makeup_glyph.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';
import 'makeup_people.dart';
import 'makeup_scroll.dart';

/// Reposição marcada: a aula, o crédito que ela gastou e o que fazer se não
/// der para ir.
class MakeupReceiptView extends StatelessWidget {
  const MakeupReceiptView({super.key, required this.receipt});

  final MakeupReceipt receipt;

  static const double _tuck = 28;
  static const double _hour = 100;
  static const double _band = 48;

  @override
  Widget build(BuildContext context) => MakeupScroll(
    key: const Key('training-makeup-done'),
    padding: const EdgeInsets.fromLTRB(
      MakeupLook.margin,
      4,
      MakeupLook.margin,
      0,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            const Positioned.fill(
              top: _band * 2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.invite,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(MakeupLook.radius),
                  ),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NotGoingEntrance.rise(child: _lesson(context)),
                NotGoingEntrance.rise(
                  delay: const Duration(milliseconds: 160),
                  child: _credit(),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),
        NotGoingEntrance.rise(
          delay: const Duration(milliseconds: 200),
          child: _notes(context.themeColors),
        ),
      ],
    ),
  );

  Widget _lesson(BuildContext context) {
    final lesson = receipt.lesson;
    final palette = MakeupPalette.of(makeupLightOf(lesson.startTime));
    return MakeupCardGround(
      palette: palette,
      orbDrop: _band,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _done(),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              MakeupLook.inset,
              16,
              MakeupLook.inset,
              MakeupLook.inset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _big(makeupLongDate(lesson.date), palette.ink),
                const SizedBox(height: 4),
                _hourLine(lesson, palette.ink),
                const SizedBox(height: MakeupLook.inset),
                _big(lesson.className, palette.ink),
                const SizedBox(height: 16),
                MakeupPeople(
                  lesson: lesson,
                  arenaName: receipt.credit.arenaName,
                  palette: palette,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _done() => Container(
    constraints: const BoxConstraints(minHeight: _band),
    padding: const EdgeInsets.symmetric(
      horizontal: MakeupLook.inset,
      vertical: 8,
    ),
    color: AppColors.win,
    child: Row(
      children: [
        const ClassTicketIcon(
          ClassTicketGlyph.check,
          size: 20,
          color: MakeupLook.ink,
          stroke: 3,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'Reposição marcada',
            style: ClassTicketText.sora(
              16,
              color: MakeupLook.ink,
              spacing: -0.16,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _hourLine(ClassMakeupOption lesson, Color ink) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          lesson.startTime,
          textScaler: TextScaler.noScaling,
          style: MakeupLook.hour(_hour, ink),
        ),
      ),
      if (lesson.endTime.isNotEmpty)
        Text(
          'às ${lesson.endTime}',
          style: ClassTicketText.sora(
            17,
            weight: FontWeight.w600,
            color: ink,
            line: 24,
          ),
        ),
    ],
  );

  static Widget _big(String text, Color ink) => Text(
    text,
    maxLines: 4,
    overflow: TextOverflow.ellipsis,
    style: ClassTicketText.sora(22, color: ink, spacing: -0.55, line: 28),
  );

  Widget _credit() => Padding(
    padding: const EdgeInsets.fromLTRB(
      MakeupLook.inset,
      16,
      MakeupLook.inset,
      16,
    ),
    child: Row(
      children: [
        const MakeupIcon(
          MakeupGlyph.ticket,
          size: _tuck,
          color: MakeupLook.ink,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '1 crédito usado',
                style: ClassTicketText.sora(
                  16,
                  color: MakeupLook.ink,
                  spacing: -0.32,
                  line: 22,
                ),
              ),
              Text(
                receipt.sourceLabel,
                style: ClassTicketText.sora(
                  13,
                  weight: FontWeight.w500,
                  color: MakeupLook.ink,
                  line: 18,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _notes(AppThemeColors colors) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'A reposição não muda sua turma fixa.',
          style: ClassTicketText.sora(15, color: colors.onSurface, line: 22),
        ),
        const SizedBox(height: 4),
        Text(
          receipt.footnote,
          style: ClassTicketText.sora(
            13,
            weight: FontWeight.w500,
            color: NotGoingLook.support(colors),
            line: 20,
          ),
        ),
      ],
    ),
  );
}

/// As saídas da reposição marcada.
class MakeupReceiptFooter extends StatelessWidget {
  const MakeupReceiptFooter({
    super.key,
    required this.onDirections,
    required this.onCalendar,
    required this.onMyClasses,
  });

  /// `null` = a aula não diz a arena (ou a data).
  final VoidCallback? onDirections;
  final VoidCallback? onCalendar;
  final VoidCallback onMyClasses;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final directions = onDirections;
    final calendar = onCalendar;
    final shortcuts = [
      if (directions != null)
        _shortcut(
          'directions',
          'Como chegar',
          ClassTicketGlyph.directions,
          directions,
        ),
      if (calendar != null)
        _shortcut(
          'calendar',
          'Pôr no calendário',
          ClassTicketGlyph.calendarAdd,
          calendar,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (shortcuts.isNotEmpty) ...[
          if (MakeupTextMetrics.of(context).isLarge)
            ...shortcuts.expand((s) => [s, const SizedBox(height: _gap)])
          else
            Row(
              spacing: _gap,
              children: [
                for (final (i, s) in shortcuts.indexed)
                  // "Pôr no calendário" é o texto mais comprido.
                  Expanded(flex: 20 + i * 5, child: s),
              ],
            ),
          const SizedBox(height: _gap),
        ],
        MakeupButton(
          key: const Key('training-makeup-submit'),
          action: MakeupAction.myClasses,
          isSolid: true,
          onTap: onMyClasses,
        ),
      ],
    );
  }

  static Widget _shortcut(
    String id,
    String label,
    ClassTicketGlyph glyph,
    VoidCallback onTap,
  ) => ClassTicketButton(
    key: Key('training-makeup-$id'),
    label: label,
    glyph: glyph,
    glyphStroke: 2.2,
    height: 52,
    radius: MakeupLook.dateRadius,
    textSize: 14,
    padding: 8,
    onTap: onTap,
  );
}
