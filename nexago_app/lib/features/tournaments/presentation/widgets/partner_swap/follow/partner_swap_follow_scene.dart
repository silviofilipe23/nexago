import 'package:flutter/material.dart';

import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../../../domain/substitution_journey_logic.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../partner_swap_button.dart';
import '../partner_swap_look.dart';
import '../partner_swap_shell.dart';
import 'partner_swap_follow_data.dart';
import 'partner_swap_follow_pieces.dart';
import 'partner_swap_outcome_stage.dart';
import 'partner_swap_wait_actions.dart';
import 'partner_swap_wait_stage.dart';

/// O que está no ar.
enum PartnerSwapFollowBusy { none, reminding, cancelling, inviting }

/// O que a pessoa pode fazer na tela.
@immutable
class PartnerSwapFollowActions {
  const PartnerSwapFollowActions({
    required this.onRemind,
    required this.onMessage,
    required this.onAskCancel,
    required this.onKeep,
    required this.onCancel,
    required this.onChooseAnother,
    required this.onInviteAgain,
    required this.onWelcome,
    required this.onFinish,
  });

  final VoidCallback onRemind;
  final VoidCallback onMessage;
  final VoidCallback onAskCancel;
  final VoidCallback onKeep;
  final VoidCallback onCancel;
  final VoidCallback onChooseAnother;
  final VoidCallback onInviteAgain;

  /// A mensagem para quem já entrou.
  final VoidCallback onWelcome;
  final VoidCallback onFinish;
}

/// A troca depois do convite: a espera, a pergunta antes de cancelar e cada
/// desfecho. É uma cena só, e as peças andam de um momento ao outro.
class PartnerSwapFollowScene extends StatelessWidget {
  const PartnerSwapFollowScene({
    super.key,
    required this.data,
    required this.header,
    required this.actions,
    required this.isConfirming,
    required this.busy,
    required this.lastReminderAt,
    required this.scroll,
  });

  final PartnerSwapFollowData data;
  final PartnerSwapHeader header;
  final PartnerSwapFollowActions actions;

  /// A tela pergunta se é para cancelar mesmo.
  final bool isConfirming;
  final PartnerSwapFollowBusy busy;
  final DateTime? lastReminderAt;
  final ScrollController scroll;

  PartnerSwapCopy get _copy => data.copy;

  @override
  Widget build(BuildContext context) => switch (data.outcome) {
    SubstitutionInviteOutcome.pending => _waiting(context),
    SubstitutionInviteOutcome.accepted => _done(context),
    _ => _rest(context),
  };

  Widget _waiting(BuildContext context) => PartnerSwapShell(
    tone: PartnerSwapTone.waiting,
    header: header,
    controller: scroll,
    glowAt: PartnerSwapWaitPlan.ring,
    stage: PartnerSwapScene(
      height: PartnerSwapWaitPlan.height,
      children: partnerSwapWaitPieces(
        data,
        isConfirming: isConfirming,
        onPulled: isConfirming ? null : actions.onAskCancel,
      ),
    ),
    below: isConfirming
        ? PartnerSwapCancelAsk(copy: _copy)
        : PartnerSwapNotes(
            color: PartnerSwapTone.waiting.ink(SpotPalette.of(context)),
            notes: [
              if (data.waitingMoney case final money?)
                (glyph: SpotGlyph.ticket, text: money),
              (glyph: SpotGlyph.leave, text: _copy.canLeave),
            ],
          ),
    footer: isConfirming
        ? PartnerSwapCancelActions(
            isBusy: busy == PartnerSwapFollowBusy.cancelling,
            onKeep: actions.onKeep,
            onCancel: actions.onCancel,
          )
        : PartnerSwapWaitActions(
            copy: _copy,
            reminderWait: PartnerSwapCopy.reminderWait(
              lastReminderAt,
              data.now,
            ),
            isReminding: busy == PartnerSwapFollowBusy.reminding,
            onRemind: actions.onRemind,
            onMessage: actions.onMessage,
            onCancel: actions.onAskCancel,
          ),
  );

  Widget _done(BuildContext context) => PartnerSwapShell(
    tone: PartnerSwapTone.done,
    header: header,
    controller: scroll,
    stage: PartnerSwapScene(
      height: PartnerSwapOutcomePlan.doneHeight,
      children: partnerSwapDonePieces(data),
    ),
    below: PartnerSwapNotes(
      color: PartnerSwapTone.done.ink(SpotPalette.of(context)),
      size: 13.5,
      gap: 12,
      notes: [
        (glyph: SpotGlyph.check, text: _copy.doneSeat),
        (glyph: SpotGlyph.bell, text: _copy.doneNotice),
        if (data.doneMoney case final money?)
          (glyph: SpotGlyph.exchange, text: money),
      ],
    ),
    footer: _Pair(
      first: PartnerSwapButton(
        // Quem deu o próprio lugar não abre mais a inscrição.
        label: _copy.isMyOwnSeat ? 'Ver torneio' : 'Ver inscrição',
        onTap: actions.onFinish,
      ),
      second: PartnerSwapButton(
        label: _copy.messageEntering,
        kind: PartnerSwapButtonKind.quiet,
        height: 50,
        textSize: 14.5,
        onTap: actions.onWelcome,
      ),
    ),
  );

  Widget _rest(BuildContext context) {
    final isInviting = busy == PartnerSwapFollowBusy.inviting;
    final canInviteAgain =
        data.outcome == SubstitutionInviteOutcome.expired &&
        data.registrationId.isNotEmpty;
    return PartnerSwapShell(
      tone: PartnerSwapTone.rest,
      header: header,
      controller: scroll,
      stage: PartnerSwapScene(
        height: PartnerSwapOutcomePlan.restHeight,
        children: partnerSwapRestPieces(data),
      ),
      below: PartnerSwapNotes(
        color: PartnerSwapTone.rest.ink(SpotPalette.of(context)),
        notes: [(glyph: SpotGlyph.check, text: _copy.keptNote)],
      ),
      footer: _Pair(
        first: PartnerSwapButton(
          label: PartnerSwapCopy.chooseAnother,
          trailing: SpotGlyph.forward,
          onTap: isInviting ? null : actions.onChooseAnother,
        ),
        second: canInviteAgain
            ? PartnerSwapButton(
                label: isInviting ? PartnerSwapCopy.sending : _copy.inviteAgain,
                kind: PartnerSwapButtonKind.quiet,
                height: 50,
                textSize: 14.5,
                isBusy: isInviting,
                onTap: actions.onInviteAgain,
              )
            : null,
      ),
    );
  }
}

class _Pair extends StatelessWidget {
  const _Pair({required this.first, this.second});

  final Widget first;
  final Widget? second;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [first, ?second],
  );
}
