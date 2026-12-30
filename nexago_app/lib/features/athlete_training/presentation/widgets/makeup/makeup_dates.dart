import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../arenas/presentation/widgets/dashed_rrect_painter.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/makeup_stack.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';

/// As datas da turma, numa fita que rola de lado; a escolhida fica à vista.
class MakeupDates extends StatefulWidget {
  const MakeupDates({
    super.key,
    required this.makeupClass,
    required this.picked,
    required this.palette,
    required this.today,
    required this.onPick,
  });

  final MakeupClass makeupClass;
  final ClassMakeupOption? picked;
  final MakeupPalette palette;
  final String today;
  final ValueChanged<ClassMakeupOption> onPick;

  @override
  State<MakeupDates> createState() => _MakeupDatesState();
}

class _MakeupDatesState extends State<MakeupDates> {
  static const double _gap = 6;

  /// Quanto da data anterior fica à mostra.
  static const double _peek = 80;

  final _scroll = ScrollController();
  double _dateWidth = 0;

  @override
  void initState() {
    super.initState();
    _revealAfterFrame(isAnimated: false);
  }

  @override
  void didUpdateWidget(MakeupDates old) {
    super.didUpdateWidget(old);
    if (old.picked?.sessionId != widget.picked?.sessionId) {
      _revealAfterFrame(isAnimated: true);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _revealAfterFrame({required bool isAnimated}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reveal(isAnimated: isAnimated);
      });

  void _reveal({required bool isAnimated}) {
    final index = widget.makeupClass.lessons.indexWhere(
      (o) => o.sessionId == widget.picked?.sessionId,
    );
    if (index < 0 || !_scroll.hasClients) return;
    final offset = (index * (_dateWidth + _gap) - _peek).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    if (!isAnimated || MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(offset);
      return;
    }
    unawaited(
      _scroll.animateTo(
        offset,
        duration: MakeupLook.swap,
        curve: ClassTicketLook.curve,
      ),
    );
  }

  /// Poucas datas enchem a largura; muitas rolam.
  double _widthFor(double room, double least) {
    final count = widget.makeupClass.lessons.length;
    final filled = (room - _gap * (count - 1)) / count;
    return math.max(filled, least);
  }

  @override
  Widget build(BuildContext context) {
    final metrics = MakeupTextMetrics.of(context);
    return SizedBox(
      height: metrics.dates,
      child: LayoutBuilder(
        builder: (context, box) {
          _dateWidth = _widthFor(
            box.maxWidth - MakeupLook.inset * 2,
            metrics.dateWidth,
          );
          return SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: MakeupLook.inset),
            child: Row(
              spacing: _gap,
              children: [
                for (final o in widget.makeupClass.lessons)
                  SizedBox(
                    width: _dateWidth,
                    height: metrics.dates,
                    child: _DateTile(
                      lesson: o,
                      tag: makeupDateTag(widget.makeupClass, o, widget.today),
                      isPicked: o.sessionId == widget.picked?.sessionId,
                      palette: widget.palette,
                      onTap: () => widget.onPick(o),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.lesson,
    required this.tag,
    required this.isPicked,
    required this.palette,
    required this.onTap,
  });

  final ClassMakeupOption lesson;
  final String tag;
  final bool isPicked;
  final MakeupPalette palette;
  final VoidCallback onTap;

  bool get _isBooked => isPicked && !lesson.full;

  @override
  Widget build(BuildContext context) => SumulaPressable(
    key: Key('training-makeup-option-${lesson.sessionId}'),
    label:
        '${makeupLongDate(lesson.date)}, ${lesson.startTime}, '
        '${makeupSpotsLabel(lesson)}',
    selected: isPicked,
    radius: MakeupLook.dateRadius,
    onTap: onTap,
    child: CustomPaint(
      foregroundPainter: lesson.full && !isPicked
          ? DashedRRectPainter(
              color: palette.dash,
              radius: MakeupLook.dateRadius,
              strokeWidth: 1.5,
            )
          : null,
      child: AnimatedContainer(
        duration: ClassTicketLook.motion(context, MakeupLook.swap),
        curve: ClassTicketLook.curve,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(MakeupLook.dateRadius),
          color: _fill,
          border: Border.all(
            width: 2,
            color: isPicked && lesson.full
                ? palette.pending
                : palette.pending.withValues(alpha: 0),
          ),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: _text()),
      ),
    ),
  );

  Color get _fill {
    if (_isBooked) return AppColors.brand;
    if (!lesson.full) return palette.chip;
    return isPicked ? palette.queuePanel : palette.chip.withValues(alpha: 0);
  }

  Widget _text() {
    final ink = _isBooked
        ? MakeupLook.ink
        : lesson.full && !isPicked
        ? palette.support
        : palette.ink;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(tag, style: ClassTicketText.mono(11, color: ink, line: 14)),
        _day(ink),
        Text(
          makeupSpotsLabel(lesson),
          style: ClassTicketText.sora(
            12,
            color: _isBooked
                ? MakeupLook.ink
                : lesson.full
                ? palette.pending
                : palette.win,
            line: 16,
          ),
        ),
      ],
    );
  }

  /// "2 jan" em dois corpos; a data ilegível sai inteira.
  Widget _day(Color ink) {
    final date = classDayMonthLabel(lesson.date).split(' ');
    return Text.rich(
      TextSpan(
        text: date.first,
        style: ClassTicketText.sora(
          27,
          weight: FontWeight.w800,
          color: ink,
          spacing: -1.08,
          line: 34,
        ),
        children: [
          if (date.length > 1)
            TextSpan(
              text: ' ${date[1]}',
              style: ClassTicketText.sora(
                12,
                weight: FontWeight.w600,
                color: ink,
              ),
            ),
        ],
      ),
      maxLines: 1,
    );
  }
}
