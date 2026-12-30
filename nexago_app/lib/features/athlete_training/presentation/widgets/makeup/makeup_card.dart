import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/makeup_stack.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';

/// O fundo de um cartão: a luz da hora e o sol (ou a lua) no canto.
class MakeupCardGround extends StatelessWidget {
  const MakeupCardGround({
    super.key,
    required this.palette,
    required this.child,
    this.orbDrop = 0,
  });

  final MakeupPalette palette;
  final Widget child;

  /// Quanto o sol desce, quando há uma faixa por cima.
  final double orbDrop;

  static const double _orb = 148;
  static const double _orbOut = -34;
  static const double _orbLow = 32;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(MakeupLook.radius)),
      boxShadow: [
        BoxShadow(
          color: Color(0x33000000),
          offset: Offset(0, -4),
          blurRadius: 12,
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(MakeupLook.radius),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: MakeupLook.down(palette.fill)),
        child: Stack(
          children: [
            Positioned(
              right: _orbOut,
              top: (palette.isOrbHigh ? _orbOut : _orbLow) + orbDrop,
              width: _orb,
              height: _orb,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: MakeupLook.down(palette.orb),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 1,
              child: ColoredBox(color: palette.edge),
            ),
            child,
          ],
        ),
      ),
    ),
  );
}

/// A turma fechada: hora, dias, próxima data com vaga e professor.
class MakeupCardCompact extends StatelessWidget {
  const MakeupCardCompact({
    super.key,
    required this.makeupClass,
    required this.palette,
    required this.today,
    required this.isWaiting,
  });

  final MakeupClass makeupClass;
  final MakeupPalette palette;
  final String today;

  /// Já entrou na fila desta turma.
  final bool isWaiting;

  /// Até onde o professor pode apertar o nome da turma.
  static const double _teacherShare = 0.6;

  /// O que o leitor de tela diz.
  static String label(MakeupClass c, String today, {required bool isWaiting}) {
    final lesson = c.entryLesson;
    final next = c.next;
    return [
      '${lesson.className}, ${c.shortDays} às ${c.startTime}',
      if (lesson.teacherName.isNotEmpty) _who(c),
      if (isWaiting) 'Você está na fila',
      next == null
          ? 'Lotada'
          : 'Próxima com vaga: ${makeupNextLabel(c, next, today)}, '
                '${makeupSpotsLabel(next)}',
      'Abrir turma',
    ].join('. ');
  }

  static String _who(MakeupClass c) {
    final first = trainingFirstName(c.entryLesson.teacherName);
    return c.entryLesson.sameTeacher && first.isNotEmpty
        ? '$first, seu professor'
        : first;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: MakeupLook.inset),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 3,
      children: MakeupTextMetrics.of(context).isLarge
          ? [_fit(_moment()), _fit(_next()), _name(), _teacher()]
          : [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(child: _fit(_moment())),
                  const SizedBox(width: 8),
                  _next(),
                ],
              ),
              LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    Expanded(child: _name()),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * _teacherShare,
                      ),
                      child: _teacher(),
                    ),
                  ],
                ),
              ),
            ],
    ),
  );

  static Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );

  Widget _moment() => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Text(
        makeupClass.startTime,
        style: ClassTicketText.sora(
          28,
          weight: FontWeight.w800,
          color: palette.ink,
          spacing: -1.26,
          line: 30,
        ),
      ),
      const SizedBox(width: 8),
      Text(
        makeupClass.shortDays,
        style: ClassTicketText.sora(15, color: palette.ink, line: 20),
      ),
    ],
  );

  Widget _next() {
    final next = makeupClass.next;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          next == null ? 'Lotada' : makeupNextLabel(makeupClass, next, today),
          style: ClassTicketText.sora(
            14,
            color: next == null ? palette.pending : palette.ink,
            line: 20,
          ),
        ),
        if (next != null) ...[
          const SizedBox(width: 6),
          Text(
            makeupSpotsLabel(next),
            style: ClassTicketText.sora(
              13,
              weight: FontWeight.w600,
              color: palette.win,
              line: 20,
            ),
          ),
        ],
      ],
    );
  }

  Widget _name() => Text(
    makeupClass.entryLesson.className,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: _small(FontWeight.w500),
  );

  Widget _teacher() => Text(
    isWaiting ? 'Você está na fila' : _who(makeupClass),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: _small(
      isWaiting || makeupClass.entryLesson.sameTeacher
          ? FontWeight.w700
          : FontWeight.w500,
    ),
  );

  TextStyle _small(FontWeight weight) => ClassTicketText.sora(
    12,
    weight: weight,
    color: palette.support,
    line: 16,
  );
}
