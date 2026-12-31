import 'package:flutter/material.dart';

import '../../../../domain/partner_swap/partner_swap_choice.dart';
import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../registration_spot/spot_atoms.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_recess.dart';
import '../../registration_spot/spot_text.dart';
import '../partner_swap_button.dart';
import '../partner_swap_look.dart';
import '../partner_swap_pieces.dart';

/// Com alguém no lugar: o convite, o que ele muda e o motivo.
class PartnerSwapOffer extends StatelessWidget {
  const PartnerSwapOffer({
    super.key,
    required this.copy,
    required this.choice,
    required this.isSending,
    required this.error,
    required this.onSend,
    required this.onClear,
    required this.onReason,
  });

  final PartnerSwapCopy copy;
  final PartnerSwapChoice choice;
  final bool isSending;

  /// Por que o convite não saiu.
  final String? error;
  final VoidCallback onSend;
  final VoidCallback onClear;
  final VoidCallback onReason;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(SpotLook.margin, 0, SpotLook.margin, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: error == null ? _offer(context) : _failure(context, error!),
    ),
  );

  List<Widget> _offer(BuildContext context) {
    final color = PartnerSwapTone.open.ink(SpotPalette.of(context));
    return [
      PartnerSwapButton(
        key: const Key('partner-swap-send'),
        label: isSending ? PartnerSwapCopy.sending : copy.invite,
        note: isSending
            ? PartnerSwapCopy.sendingNote
            : PartnerSwapCopy.inviteTerm,
        trailing: SpotGlyph.send,
        isBusy: isSending,
        onTap: isSending ? null : onSend,
      ),
      const SizedBox(height: 11),
      for (final (glyph, text) in [
        (SpotGlyph.bellOff, copy.silence),
        if (copy.money case final money?) (SpotGlyph.ticket, money),
      ])
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 0, 4),
          child: PartnerSwapNote(
            glyph: glyph,
            text: text,
            color: color,
            size: 12.5,
          ),
        ),
      const SizedBox(height: 4),
      _ReasonRow(choice: choice, onTap: isSending ? null : onReason),
    ];
  }

  List<Widget> _failure(BuildContext context, String error) => [
    Semantics(
      liveRegion: true,
      child: PartnerSwapNote(
        glyph: SpotGlyph.alert,
        text: error,
        color: SpotPalette.of(context).error,
      ),
    ),
    const SizedBox(height: 14),
    PartnerSwapButton(
      key: const Key('partner-swap-choose-another'),
      label: PartnerSwapCopy.chooseAnother,
      onTap: onClear,
    ),
    const SizedBox(height: 10),
    PartnerSwapButton(
      key: const Key('partner-swap-send-again'),
      kind: PartnerSwapButtonKind.quiet,
      label: 'Tentar de novo',
      height: 48,
      textSize: 15,
      onTap: onSend,
    ),
  ];
}

/// "Dizer o motivo", cavado no tampo.
class _ReasonRow extends StatelessWidget {
  const _ReasonRow({required this.choice, required this.onTap});

  final PartnerSwapChoice choice;
  final VoidCallback? onTap;

  static const double _radius = 18;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final label = PartnerSwapCopy.reasonRow(
      choice.reason,
      hasNote: choice.hasNote,
    );
    final hasReason = choice.reason != null || choice.hasNote;
    final note = hasReason ? 'vai para o organizador' : 'opcional';
    return SpotPressable(
      key: const Key('partner-swap-reason'),
      radius: _radius,
      label: '$label, $note',
      onTap: onTap,
      child: SpotRecess(
        radius: _radius,
        depth: 3,
        child: Container(
          constraints: const BoxConstraints(minHeight: SpotLook.minTarget),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(label, style: _style(palette.text, FontWeight.w700)),
                    Text(
                      note,
                      style: _style(
                        PartnerSwapLook.note(palette),
                        FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              RotatedBox(
                quarterTurns: 3,
                child: SpotIcon(
                  SpotGlyph.chevron,
                  size: 18,
                  color: palette.support,
                  stroke: 2.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static TextStyle _style(Color color, FontWeight weight) =>
      SpotText.sora(13, weight: weight, color: color, spacing: -0.3, line: 18);
}
