import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/domain/agenda/class_ticket_models.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_presence.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_atoms.dart';
import 'wallet_glyph.dart';
import 'wallet_look.dart';
import 'wallet_shape.dart';
import 'wallet_stamp.dart';

/// O que os ingressos acionam.
@immutable
class WalletActions {
  const WalletActions({
    required this.onGoing,
    required this.onNotGoing,
    required this.onChange,
    required this.onCheckIn,
    required this.onMakeup,
    required this.onOpen,
  });

  final ValueChanged<WalletTicket> onGoing;
  final ValueChanged<WalletTicket> onNotGoing;

  /// "Mudar resposta": o canhoto volta a perguntar.
  final ValueChanged<WalletTicket> onChange;
  final ValueChanged<WalletTicket> onCheckIn;
  final ValueChanged<WalletTicket> onMakeup;

  /// O detalhe da aula.
  final ValueChanged<WalletTicket> onOpen;
}

/// O canhoto do ingresso da frente: a presença, no alcance do polegar.
class WalletStub extends StatelessWidget {
  const WalletStub({
    super.key,
    required this.ticket,
    required this.isChanging,
    required this.actions,
  });

  final WalletTicket ticket;
  final bool isChanging;
  final WalletActions actions;

  bool get _asks =>
      ticket.stub is TicketStubAsk || isChanging && ticket.canRespond;

  @override
  Widget build(BuildContext context) {
    final paper = WalletPaperLook.of(ticket.paper);
    final stub = ticket.stub;
    final isAway = !_asks && stub is TicketStubAway;
    final fill = switch (stub) {
      _ when !isAway => paper.stub,
      _ when ticket.hasCredit => WalletLook.creditPaper,
      _ => const LinearGradient(colors: [Color(0xFF2A2A2F), Color(0xFF2A2A2F)]),
    };
    return ClipPath(
      clipper: ticket.paper == WalletPaper.draft
          ? null
          : const WalletCutClipper(WalletCut.top),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: fill),
        child: AnimatedSwitcher(
          duration: ClassTicketLook.motion(context, ClassTicketLook.swap),
          reverseDuration: Duration.zero,
          switchInCurve: WalletLook.curve,
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          child: KeyedSubtree(
            key: ValueKey((stub.runtimeType, _asks, ticket.hasCredit)),
            child: _content(paper),
          ),
        ),
      ),
    );
  }

  Widget _content(WalletPaperLook paper) {
    final stub = ticket.stub;
    if (_asks) return _Ask(ticket: ticket, actions: actions);
    return switch (stub) {
      TicketStubGoing() => _Going(ticket: ticket, actions: actions),
      TicketStubCheckIn() => _CheckIn(
        ticket: ticket,
        stub: stub,
        actions: actions,
      ),
      TicketStubAway() => _Away(ticket: ticket, stub: stub, actions: actions),
      TicketStubInfo(:final title, :final note) => _Reading(
        ticket: ticket,
        text: [title, ?note].join('. '),
        ink: paper.stubInk,
        actions: actions,
      ),
      _ => _Reading(
        ticket: ticket,
        text: ticket.note,
        ink: paper.stubInk,
        actions: actions,
      ),
    };
  }
}

const _pad = EdgeInsets.fromLTRB(16, 14, 16, 10);

class _Ask extends StatelessWidget {
  const _Ask({required this.ticket, required this.actions});

  final WalletTicket ticket;
  final WalletActions actions;

  @override
  Widget build(BuildContext context) {
    final hint = switch (ticket.stub) {
      TicketStubAsk(:final hint) || TicketStubGoing(:final hint) => hint,
      _ => null,
    };
    return Padding(
      padding: _pad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: WalletButton(
                  key: Key('training-row-going-${ticket.id}'),
                  label: 'Vou',
                  fill: AppColors.win,
                  glyph: WalletGlyph.check,
                  textSize: 17,
                  onTap: () => actions.onGoing(ticket),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: WalletButton(
                  key: Key('training-row-not-going-${ticket.id}'),
                  label: 'Não vou',
                  textSize: 17,
                  onTap: () => actions.onNotGoing(ticket),
                ),
              ),
            ],
          ),
          if (hint != null) ...[
            const SizedBox(height: 8),
            Expanded(child: Center(child: _Hint(hint))),
          ],
        ],
      ),
    );
  }
}

/// "Não vai? Avise até 17:00 e ganhe 1 crédito de reposição".
class _Hint extends StatelessWidget {
  const _Hint(this.hint);

  final ClassTicketHint hint;

  @override
  Widget build(BuildContext context) {
    final strong = hint.strong;
    return Text.rich(
      TextSpan(
        text: hint.lead,
        children: [
          if (strong != null)
            TextSpan(
              // Inteiro na linha de baixo, em vez de quebrar no meio.
              text: ' ${strong.replaceAll(' ', '\u00A0')}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: hint.isCredit
                    ? WalletLook.creditText
                    : WalletLook.warnText,
              ),
            ),
        ],
      ),
      textAlign: TextAlign.center,
      style: ClassTicketText.sora(
        12,
        weight: FontWeight.w500,
        color: WalletLook.paperSupport,
        line: 17,
      ),
    );
  }
}

class _Going extends StatelessWidget {
  const _Going({required this.ticket, required this.actions});

  final WalletTicket ticket;
  final WalletActions actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 8, 16, 8),
    child: Row(
      children: [
        WalletGoingStamp(date: classDayMonthLabel(ticket.training.dateKey)),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Presença confirmada',
                  style: ClassTicketText.sora(
                    16,
                    color: WalletLook.ink,
                    line: 22,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              WalletButton(
                key: Key('training-row-change-${ticket.id}'),
                label: 'Mudar resposta',
                height: 44,
                textSize: 14,
                onTap: () => actions.onChange(ticket),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CheckIn extends StatelessWidget {
  const _CheckIn({
    required this.ticket,
    required this.stub,
    required this.actions,
  });

  final WalletTicket ticket;
  final TicketStubCheckIn stub;
  final WalletActions actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WalletButton(
          key: Key('training-row-checkin-${ticket.id}'),
          label: 'Fazer check-in',
          fill: AppColors.brand,
          glyph: WalletGlyph.enter,
          textSize: 17,
          onTap: () => actions.onCheckIn(ticket),
        ),
        Expanded(
          child: Row(
            children: [
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  stub.note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ClassTicketText.sora(
                    14,
                    weight: stub.isConfirmed
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: stub.isConfirmed
                        ? WalletLook.stamp
                        : WalletLook.paperSupport,
                    line: 18,
                  ),
                ),
              ),
              if (ticket.canRespond)
                WalletTextLink(
                  key: Key('training-row-change-${ticket.id}'),
                  label: stub.isConfirmed ? 'Mudar' : 'Responder',
                  onTap: () => actions.onChange(ticket),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Ação pequena sublinhada, com alvo inteiro.
class WalletTextLink extends StatelessWidget {
  const WalletTextLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SumulaPressable(
    label: label,
    radius: 12,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(
        minWidth: ClassTicketLook.minTarget,
        minHeight: ClassTicketLook.minTarget,
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        label,
        style: ClassTicketText.sora(
          14,
          color: WalletLook.ink,
          line: 18,
        ).copyWith(decoration: TextDecoration.underline),
      ),
    ),
  );
}

class _Away extends StatelessWidget {
  const _Away({
    required this.ticket,
    required this.stub,
    required this.actions,
  });

  final WalletTicket ticket;
  final TicketStubAway stub;
  final WalletActions actions;

  @override
  Widget build(BuildContext context) {
    final until = ticket.creditUntil;
    final hasCredit = ticket.hasCredit;
    final ink = hasCredit ? WalletLook.ink : WalletLook.light;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: hasCredit
                    ? _creditLine(ink, until)
                    : Text(
                        stub.note,
                        style: ClassTicketText.sora(
                          14,
                          weight: FontWeight.w600,
                          color: ink,
                          line: 20,
                        ),
                      ),
              ),
            ),
          ),
          Row(
            children: [
              if (hasCredit)
                Expanded(
                  flex: 11,
                  child: WalletButton(
                    key: Key('training-row-status-${ticket.id}'),
                    label: 'Escolher horário',
                    fill: WalletLook.ink,
                    ink: WalletLook.light,
                    onTap: () => actions.onMakeup(ticket),
                  ),
                ),
              if (hasCredit && stub.canReturn) const SizedBox(width: 8),
              if (stub.canReturn)
                Expanded(
                  flex: 7,
                  child: WalletButton(
                    key: Key('training-row-going-${ticket.id}'),
                    label: 'Agora vou',
                    ink: ink,
                    onTap: () => actions.onGoing(ticket),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _creditLine(Color ink, String? until) => Row(
    children: [
      Text(
        '+1',
        style: ClassTicketText.sora(
          28,
          weight: FontWeight.w800,
          color: ink,
          spacing: -1.4,
          line: 32,
        ),
      ),
      const SizedBox(width: 10),
      Text(
        'crédito de reposição',
        style: ClassTicketText.sora(15, color: ink, line: 20),
      ),
      if (until != null) ...[
        const SizedBox(width: 12),
        Text(
          'até $until',
          style: ClassTicketText.sora(12, color: ink, line: 16),
        ),
      ],
    ],
  );
}

/// Sem nada a responder aqui: uma frase e o caminho para a aula.
class _Reading extends StatelessWidget {
  const _Reading({
    required this.ticket,
    required this.text,
    required this.ink,
    required this.actions,
  });

  final WalletTicket ticket;
  final String text;
  final Color ink;
  final WalletActions actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ClassTicketText.sora(
                  13,
                  weight: FontWeight.w500,
                  color: ink,
                  line: 18,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        WalletButton(
          key: Key('training-row-open-${ticket.id}'),
          label: 'Ver aula',
          ink: ink,
          onTap: () => actions.onOpen(ticket),
        ),
      ],
    ),
  );
}
