import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_glyph.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/makeup_stack.dart';
import 'makeup_dates.dart';
import 'makeup_glyph.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';
import 'makeup_people.dart';

/// O que o cartão aberto diz da fila.
MakeupPanelText makeupQueuePanel({required bool isWaiting}) => isWaiting
    ? (
        title: 'Você entrou na fila',
        body: 'A arena avisa quando abrir vaga. Seu crédito continua com você.',
      )
    : (
        title: 'Lotada. Entre na fila da turma',
        body: 'Não é uma reserva. Seu crédito continua com você.',
      );

/// A turma aberta: dias, hora de cartaz, professor, quadra e as datas.
class MakeupCardBody extends StatelessWidget {
  const MakeupCardBody({
    super.key,
    required this.makeupClass,
    required this.lesson,
    required this.arenaName,
    required this.palette,
    required this.hourSize,
    required this.today,
    required this.isPicked,
    required this.isWaiting,
    required this.onPick,
  });

  final MakeupClass makeupClass;

  /// A data mostrada: a escolhida, ou a que viria escolhida ao abrir.
  final ClassMakeupOption lesson;
  final String arenaName;
  final MakeupPalette palette;
  final double hourSize;
  final String today;

  /// A escolhida da tela é desta turma.
  final bool isPicked;
  final bool isWaiting;
  final ValueChanged<ClassMakeupOption> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: MakeupTextMetrics.bodyPad),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _inset(_moment()),
        _inset(_who(MakeupTextMetrics.of(context).nameLines)),
        MakeupDates(
          makeupClass: makeupClass,
          picked: isPicked ? lesson : null,
          palette: palette,
          today: today,
          onPick: onPick,
        ),
        if (isPicked && lesson.full)
          _inset(_QueuePanel(palette: palette, isWaiting: isWaiting)),
      ],
    ),
  );

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: MakeupLook.inset),
    child: child,
  );

  Widget _moment() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        makeupClass.longDays,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ClassTicketText.sora(
          19,
          color: palette.ink,
          spacing: -0.38,
          line: 24,
        ),
      ),
      const SizedBox(height: 2),
      MakeupHour(lesson: lesson, size: hourSize, color: palette.ink),
    ],
  );

  Widget _who(int nameLines) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        lesson.className,
        maxLines: nameLines,
        overflow: TextOverflow.ellipsis,
        style: ClassTicketText.sora(
          18,
          color: palette.ink,
          spacing: -0.36,
          line: 24,
        ),
      ),
      const SizedBox(height: MakeupTextMetrics.nameGap),
      MakeupPeople(lesson: lesson, arenaName: arenaName, palette: palette),
    ],
  );
}

/// "09:00 às 10:30", com a primeira hora enorme.
class MakeupHour extends StatelessWidget {
  const MakeupHour({
    super.key,
    required this.lesson,
    required this.size,
    required this.color,
  });

  final ClassMakeupOption lesson;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: size * MakeupLook.hourLine,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            lesson.startTime,
            textScaler: TextScaler.noScaling,
            style: MakeupLook.hour(size, color),
          ),
          if (lesson.endTime.isNotEmpty) ...[
            const SizedBox(width: 10),
            Text(
              'às ${lesson.endTime}',
              style: ClassTicketText.sora(
                16,
                weight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _QueuePanel extends StatelessWidget {
  const _QueuePanel({required this.palette, required this.isWaiting});

  final MakeupPalette palette;
  final bool isWaiting;

  @override
  Widget build(BuildContext context) {
    final text = makeupQueuePanel(isWaiting: isWaiting);
    return Container(
      key: const Key('training-makeup-queue-panel'),
      padding: const EdgeInsets.symmetric(
        horizontal: MakeupTextMetrics.panelSide,
        vertical: MakeupTextMetrics.panelPad,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MakeupLook.dateRadius),
        color: isWaiting ? palette.waitingPanel : palette.queuePanel,
      ),
      child: Row(
        children: [
          _disc(),
          const SizedBox(width: MakeupTextMetrics.panelSide),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text.title,
                  style: MakeupTextMetrics.titleStyle.copyWith(
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: MakeupTextMetrics.panelGap),
                Text(
                  text.body,
                  style: MakeupTextMetrics.panelStyle.copyWith(
                    color: palette.support,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _disc() => Container(
    width: MakeupTextMetrics.discSize,
    height: MakeupTextMetrics.discSize,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: isWaiting ? AppColors.win : AppColors.pending,
    ),
    child: isWaiting
        ? const ClassTicketIcon(
            ClassTicketGlyph.check,
            size: 20,
            color: MakeupLook.ink,
            stroke: 2.4,
          )
        : const MakeupIcon(MakeupGlyph.queue, size: 20, color: MakeupLook.ink),
  );
}
