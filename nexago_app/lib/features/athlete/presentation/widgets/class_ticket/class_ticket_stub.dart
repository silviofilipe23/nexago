import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/agenda/class_story.dart';
import '../../../domain/agenda/class_ticket_models.dart';
import 'class_ticket_button.dart';
import 'class_ticket_glyph.dart';
import 'class_ticket_look.dart';
import 'class_ticket_shape.dart';
import 'class_ticket_stub_parts.dart';

/// O que o canhoto aciona. Quem decide o que aparece é o [ClassTicketStub].
@immutable
class ClassTicketStubActions {
  const ClassTicketStubActions({
    required this.onGoing,
    required this.onNotGoing,
    required this.onCheckIn,
    required this.onMakeup,
    this.isSending = false,
  });

  final VoidCallback onGoing;
  final VoidCallback onNotGoing;
  final VoidCallback onCheckIn;
  final ValueChanged<String> onMakeup;

  /// O "Vou" está a caminho: nada mais responde até voltar.
  final bool isSending;
}

/// O canhoto: a presença do atleta, abaixo do picote.
class ClassTicketStubFace extends StatelessWidget {
  const ClassTicketStubFace({
    super.key,
    required this.ticket,
    required this.palette,
    required this.minHeight,
    required this.actions,
    required this.stats,
  });

  final ClassTicket ticket;
  final ClassTicketPalette palette;
  final double minHeight;
  final ClassTicketStubActions actions;

  /// Só quando o canhoto é [TicketStubNumbers].
  final ClassStoryStats? stats;

  @override
  Widget build(BuildContext context) => ClassTicketStubPaper(
    child: AnimatedContainer(
      duration: ClassTicketLook.motion(context, ClassTicketLook.swap),
      color: palette.stub,
      constraints: BoxConstraints(minHeight: minHeight),
      child: AnimatedSwitcher(
        duration: ClassTicketLook.motion(context, ClassTicketLook.swap),
        reverseDuration: Duration.zero,
        switchInCurve: ClassTicketLook.curve,
        transitionBuilder: _rise,
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.passthrough, children: [...previous, ?current]),
        child: KeyedSubtree(
          key: ValueKey(ticket.stub.runtimeType),
          child: _content(context),
        ),
      ),
    ),
  );

  static Widget _rise(Widget child, Animation<double> animation) =>
      FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      );

  Widget _content(BuildContext context) {
    final stub = ticket.stub;
    if (stub is TicketStubCanceled) return _Canceled(title: stub.title);
    final stats = this.stats;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ClassTicketLook.blockInset,
        14,
        ClassTicketLook.blockInset,
        14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!ticket.entry.isTeacher) ...[
            _Header(ticket: ticket),
            const SizedBox(height: 8),
          ],
          switch (stub) {
            TicketStubAsk() => _Ask(stub: stub, actions: actions),
            TicketStubGoing() => _Going(stub: stub, actions: actions),
            TicketStubCheckIn() => _CheckIn(stub: stub, actions: actions),
            TicketStubAway() => _Away(stub: stub, actions: actions),
            TicketStubInfo() => _Info(stub: stub),
            TicketStubNumbers() =>
              stats == null
                  ? const SizedBox.shrink()
                  : ClassTicketNumbers(stats: stats),
            TicketStubCanceled() => const SizedBox.shrink(),
          },
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.ticket});

  final ClassTicket ticket;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final attendance = ticket.attendance;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      // Com a fonte grande, a chamada desce em vez de cortar.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [
          Text(
            'SUA PRESENÇA',
            style: ClassTicketText.mono(
              10.5,
              color: ClassTicketLook.quiet(colors),
              line: 16,
            ),
          ),
          if (attendance != null)
            Text(
              attendance,
              style: ClassTicketText.sora(
                11.5,
                weight: FontWeight.w600,
                color: ticket.isPresent
                    ? ClassTicketLook.positive(colors)
                    : ClassTicketLook.quiet(colors),
                spacing: -0.1,
                line: 16,
              ),
            ),
        ],
      ),
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask({required this.stub, required this.actions});

  final TicketStubAsk stub;
  final ClassTicketStubActions actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 4),
      Row(
        children: [
          Expanded(
            child: ClassTicketButton(
              key: const Key('class-ticket-going'),
              label: 'Vou',
              fill: AppColors.win,
              ink: ClassTicketLook.onWin,
              glyph: ClassTicketGlyph.check,
              glow: true,
              isBusy: actions.isSending,
              onTap: actions.isSending ? null : actions.onGoing,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClassTicketButton(
              key: const Key('class-ticket-not-going'),
              label: 'Não vou',
              onTap: actions.isSending ? null : actions.onNotGoing,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      ClassTicketHintText(stub.hint, isCentered: true),
    ],
  );
}

class _Going extends StatelessWidget {
  const _Going({required this.stub, required this.actions});

  final TicketStubGoing stub;
  final ClassTicketStubActions actions;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ClassTicketStatusLine(
        title: 'Presença confirmada',
        note: stub.checkInOpens,
        mark: ClassTicketMark.positive,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          const SizedBox(width: 4),
          Expanded(child: ClassTicketHintText(stub.hint)),
          const SizedBox(width: 12),
          ClassTicketButton(
            key: const Key('class-ticket-not-going'),
            label: 'Não vou',
            height: 48,
            radius: 16,
            textSize: 14,
            padding: 20,
            onTap: actions.onNotGoing,
          ),
        ],
      ),
    ],
  );
}

class _CheckIn extends StatelessWidget {
  const _CheckIn({required this.stub, required this.actions});

  final TicketStubCheckIn stub;
  final ClassTicketStubActions actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: ClassTicketStatusLine(
              title: stub.title,
              note: stub.note,
              noteColor: stub.isConfirmed
                  ? ClassTicketLook.positive(context.themeColors)
                  : null,
            ),
          ),
          if (stub.canDecline) ...[
            const SizedBox(width: 12),
            ClassTicketButton(
              key: const Key('class-ticket-not-going'),
              label: 'Não vou',
              height: ClassTicketLook.minTarget,
              radius: 16,
              textSize: 13.5,
              padding: 16,
              onTap: actions.onNotGoing,
            ),
          ],
        ],
      ),
      const SizedBox(height: 10),
      ClassTicketButton(
        key: const Key('class-ticket-check-in'),
        label: 'Fazer check-in',
        fill: AppColors.brand,
        ink: ClassTicketLook.onTone,
        glyph: ClassTicketGlyph.scanCheck,
        glyphStroke: 2.3,
        glow: true,
        onTap: actions.onCheckIn,
      ),
    ],
  );
}

class _Away extends StatelessWidget {
  const _Away({required this.stub, required this.actions});

  final TicketStubAway stub;
  final ClassTicketStubActions actions;

  static const double _returnWidth = 92;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final credit = stub.creditId;
    final again = ClassTicketButton(
      key: const Key('class-ticket-going'),
      label: 'Vou',
      textSize: 15.5,
      isBusy: actions.isSending,
      onTap: actions.isSending ? null : actions.onGoing,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClassTicketStatusLine(
          title: stub.title,
          note: stub.note,
          noteColor: credit != null
              ? ClassTicketLook.credit(colors)
              : stub.isLate
              ? colors.pending
              : null,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (credit != null)
              Expanded(
                child: ClassTicketButton(
                  key: const Key('class-ticket-makeup'),
                  label: 'Escolher horário',
                  textSize: 15.5,
                  fill: AppColors.invite,
                  ink: ClassTicketLook.onInvite,
                  onTap: actions.isSending
                      ? null
                      : () => actions.onMakeup(credit),
                ),
              ),
            if (stub.canReturn && credit != null) ...[
              const SizedBox(width: 8),
              SizedBox(width: _returnWidth, child: again),
            ] else if (stub.canReturn)
              Expanded(child: again),
          ],
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.stub});

  final TicketStubInfo stub;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: ClassTicketStatusLine(
      title: stub.title,
      note: stub.note,
      mark: stub.isPositive ? ClassTicketMark.positive : null,
    ),
  );
}

class _Canceled extends StatelessWidget {
  const _Canceled({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(ClassTicketLook.blockInset),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const ClassTicketMarkDisc(ClassTicketMark.negative),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: ClassTicketText.sora(
            16,
            color: context.themeColors.onSurface,
            spacing: -0.4,
            line: 22,
          ),
        ),
      ],
    ),
  );
}
