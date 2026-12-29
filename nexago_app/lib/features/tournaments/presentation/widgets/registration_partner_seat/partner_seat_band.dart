import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../../domain/registration_partner_seat/partner_seat_spot.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_look.dart';

/// O que a faixa diz ao lado dos discos, com o teclado aberto.
class PartnerSeatBand extends StatelessWidget {
  const PartnerSeatBand({
    super.key,
    required this.spot,
    required this.copy,
    required this.chosen,
    required this.isBusy,
    required this.onInvite,
  });

  final PartnerSeatSpot spot;
  final PartnerSeatCopy copy;
  final PartnerSeatPerson? chosen;
  final bool isBusy;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final guest = chosen;
    final lines = _lines();
    if (guest == null) return _Lines(lines: lines);
    // Na faixa do elenco não cabe "para a equipe".
    final text = 'Convidar ${guest.firstName}';
    return LayoutBuilder(
      builder: (context, box) {
        final pill = _InvitePill.widthOf(context, text, isBusy: isBusy);
        final hasLines =
            !spot.isTeam && box.maxWidth - pill - _gap >= _minLines;
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: _gap,
          children: [
            if (hasLines) Expanded(child: _Lines(lines: lines)),
            Flexible(
              flex: hasLines ? 0 : 1,
              child: _InvitePill(
                text: text,
                label: copy.inviteLabel(guest.firstName),
                isBusy: isBusy,
                onTap: onInvite,
              ),
            ),
          ],
        );
      },
    );
  }

  static const double _gap = 8;

  /// Abaixo disso o valor sai: o botão com o nome inteiro vale mais.
  static const double _minLines = 60;

  ({String title, String note}) _lines() {
    final share = spot.shareLabel;
    if (spot.isTeam) {
      final open = spot.openCount;
      return (
        title: spot.rosterLabel,
        note: open == 1 ? '1 vaga para convidar' : '$open vagas para convidar',
      );
    }
    if (chosen != null) {
      return share == null
          ? (title: 'No lugar', note: 'Falta convidar')
          : (title: share, note: 'cada parte');
    }
    return (
      title: 'Lugar aberto',
      note: share == null ? 'Quem joga com você?' : '$share cada parte',
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines({required this.lines});

  final ({String title, String note}) lines;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return MergeSemantics(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PartnerSeatFitText(
            lines.title,
            alignment: Alignment.centerLeft,
            style: SpotText.sora(
              14,
              color: palette.text,
              spacing: -0.35,
              line: 19,
            ),
          ),
          PartnerSeatFitText(
            lines.note,
            alignment: Alignment.centerLeft,
            style: SpotText.sora(
              12,
              weight: FontWeight.w500,
              color: palette.support,
              spacing: -0.1,
              line: 17,
            ),
          ),
        ],
      ),
    );
  }
}

class _InvitePill extends StatelessWidget {
  const _InvitePill({
    required this.text,
    required this.label,
    required this.isBusy,
    required this.onTap,
  });

  final String text;
  final String label;
  final bool isBusy;
  final VoidCallback? onTap;

  static const double _side = 16;
  static const double _gap = 8;
  static const double _spinner = 16;
  static final TextStyle _style = SpotText.sora(
    14,
    weight: FontWeight.w800,
    color: SpotLook.ink,
    spacing: -0.4,
    line: 20,
  );

  static double widthOf(
    BuildContext context,
    String text, {
    required bool isBusy,
  }) =>
      _side * 2 +
      PartnerSeatFitText.widthOf(context, text, _style) +
      (isBusy ? _gap + _spinner : 0);

  @override
  Widget build(BuildContext context) => SpotPressable(
    key: const Key('partner-seat-invite-band'),
    label: label,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: SpotLook.minTarget),
      padding: const EdgeInsets.symmetric(horizontal: _side),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(999)),
        gradient: PartnerSeatLook.action,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _gap,
        children: [
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style,
            ),
          ),
          if (isBusy)
            const SpotSpinner(
              size: _spinner,
              stroke: 2.4,
              color: SpotLook.ink,
              sweep: 0.6,
            ),
        ],
      ),
    ),
  );
}
