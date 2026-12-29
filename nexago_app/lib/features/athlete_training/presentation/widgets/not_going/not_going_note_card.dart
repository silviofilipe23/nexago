import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/not_going_note.dart';
import 'not_going_glyph.dart';
import 'not_going_look.dart';
import 'not_going_motion.dart';

/// O recado como o professor vai ler: o motivo, a frase, a turma e a mensagem
/// que está sendo escrita. Dá um salto curto quando é enviado.
class NotGoingNoteCard extends StatefulWidget {
  const NotGoingNoteCard({
    super.key,
    required this.note,
    required this.reason,
    required this.message,
  });

  final NotGoingNote note;

  /// O id do motivo.
  final String reason;
  final String message;

  @override
  State<NotGoingNoteCard> createState() => _NotGoingNoteCardState();
}

class _NotGoingNoteCardState extends State<NotGoingNoteCard>
    with SingleTickerProviderStateMixin {
  /// Cabe na folga acima do cartão: mais alto, o topo sairia cortado.
  static const double _liftBy = 10;
  static const double _liftScale = 0.02;

  late final AnimationController _lift = AnimationController(
    vsync: this,
    duration: NotGoingLook.lift,
  );
  late final Animation<double> _height = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 0,
        end: 1,
      ).chain(CurveTween(curve: ClassTicketLook.curve)),
      weight: 45,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: 0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 55,
    ),
  ]).animate(_lift);

  @override
  void didUpdateWidget(NotGoingNoteCard old) {
    super.didUpdateWidget(old);
    final justSent = widget.note.isSent && !old.note.isSent;
    if (justSent && !MediaQuery.disableAnimationsOf(context)) _lift.forward();
  }

  @override
  void dispose() {
    _lift.dispose();
    super.dispose();
  }

  /// O cartão numa frase só, na ordem em que se lê.
  String get _spoken => [
    if (widget.note.goesToTeacher) 'Recado para o professor',
    widget.note.phrase.replaceAll('\n', ' '),
    widget.note.classLine,
    if (widget.note.goesToTeacher)
      'Motivo: ${notGoingReasonLabel(widget.reason)}',
    if (widget.message.isNotEmpty) 'Mensagem: ${widget.message}',
    if (widget.note.isSent) ?widget.note.seal,
  ].where((s) => s.isNotEmpty).join('. ');

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _height,
    builder: (_, child) => Transform.translate(
      offset: Offset(0, -_liftBy * _height.value),
      child: Transform.scale(
        scale: 1 + _liftScale * _height.value,
        child: child,
      ),
    ),
    child: Semantics(
      container: true,
      label: _spoken,
      excludeSemantics: true,
      child: _Paper(
        note: widget.note,
        reason: widget.reason,
        message: widget.message,
      ),
    ),
  );
}

class _Paper extends StatelessWidget {
  const _Paper({
    required this.note,
    required this.reason,
    required this.message,
  });

  final NotGoingNote note;
  final String reason;
  final String message;

  @override
  Widget build(BuildContext context) {
    final paper = NotGoingPaper.of(context.themeColors);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        NotGoingLook.cardInset,
        16,
        NotGoingLook.cardInset,
        18,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NotGoingLook.cardRadius),
        gradient: NotGoingLook.down(paper.fill),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(
              alpha: context.themeColors.isDark ? 0.55 : 0.28,
            ),
            offset: const Offset(0, 10),
            blurRadius: 24,
            spreadRadius: -6,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NotGoingGrow(child: _labels(paper)),
          _Phrase(note.phrase, isCompact: message.length > _longMessage),
          if (note.classLine.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              note.classLine,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ClassTicketText.sora(
                13,
                weight: FontWeight.w600,
                color: paper.soft,
                spacing: -0.2,
                line: 20,
              ),
            ),
          ],
          _Message(message),
        ],
      ),
    );
  }

  /// Daí para cima a frase encolhe e dá lugar à mensagem.
  static const int _longMessage = 160;

  /// O motivo e o selo; sem nenhum dos dois, a frase abre o cartão.
  Widget _labels(NotGoingPaper paper) {
    final seal = note.seal;
    if (!note.goesToTeacher && seal == null) {
      return const SizedBox(width: double.infinity);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          if (note.goesToTeacher) _ReasonTag(reason),
          if (note.isSent && seal != null)
            NotGoingEntrance.stamp(
              delay: const Duration(milliseconds: 220),
              alignment: Alignment.centerRight,
              child: _Tag(
                glyph: NotGoingGlyph.check,
                stroke: 3,
                label: seal,
                fill: NotGoingPaper.sent,
                ink: NotGoingPaper.onSent,
              ),
            )
          else if (seal != null)
            Text(
              seal,
              style: ClassTicketText.mono(10.5, color: paper.soft, line: 16),
            ),
        ],
      ),
    );
  }
}

/// A etiqueta do motivo: a nova sobe das teclas para o lugar da antiga.
class _ReasonTag extends StatelessWidget {
  const _ReasonTag(this.reason);

  final String reason;

  @override
  Widget build(BuildContext context) {
    final paper = NotGoingPaper.of(context.themeColors);
    return AnimatedSwitcher(
      duration: NotGoingLook.motion(context, NotGoingLook.tag),
      switchInCurve: ClassTicketLook.curve,
      layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.57),
            end: Offset.zero,
          ).animate(animation),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.8, end: 1).animate(animation),
            alignment: Alignment.bottomLeft,
            child: child,
          ),
        ),
      ),
      child: _Tag(
        key: ValueKey(reason),
        glyph: NotGoingGlyph.ofReason(reason),
        label: notGoingReasonLabel(reason),
        fill: paper.tag,
        ink: paper.onTag,
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    super.key,
    required this.glyph,
    required this.label,
    required this.fill,
    required this.ink,
    this.stroke = 2.2,
  });

  final NotGoingGlyph glyph;
  final String label;
  final Color fill;
  final Color ink;
  final double stroke;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 28),
    padding: const EdgeInsets.fromLTRB(9, 4, 12, 4),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NotGoingIcon(glyph, size: 15, color: ink, stroke: stroke),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ClassTicketText.sora(
              12.5,
              color: ink,
              spacing: -0.2,
              line: 18,
            ),
          ),
        ),
      ],
    ),
  );
}

/// A frase do recado, em duas linhas: um nome comprido encolhe as duas.
class _Phrase extends StatelessWidget {
  const _Phrase(this.text, {required this.isCompact});

  final String text;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final ink = NotGoingPaper.of(context.themeColors).ink;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: AnimatedDefaultTextStyle(
        duration: NotGoingLook.motion(context, NotGoingLook.swap),
        curve: ClassTicketLook.curve,
        style: isCompact
            ? ClassTicketText.sora(
                22,
                weight: FontWeight.w800,
                color: ink,
                spacing: -0.8,
                line: 26,
              )
            : ClassTicketText.sora(
                28,
                weight: FontWeight.w800,
                color: ink,
                spacing: -1.2,
                line: 33,
              ),
        child: Text(text),
      ),
    );
  }
}

/// A mensagem aparece no cartão enquanto é digitada.
class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => NotGoingGrow(
    child: text.isEmpty
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              text,
              style: ClassTicketText.sora(
                14,
                weight: FontWeight.w500,
                color: NotGoingPaper.of(context.themeColors).body,
                spacing: -0.2,
                line: 19,
              ),
            ),
          ),
  );
}
