import 'package:flutter/material.dart';

import '../../../domain/partner_invite_seat/partner_invite_copy.dart';
import '../../../domain/partner_invite_seat/partner_invite_scene.dart';
import '../registration_spot/spot_disc.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import 'partner_invite_look.dart';
import 'partner_invite_term_panel.dart';

/// "Recusar o convite de Bia?", no pé da tela.
class PartnerInviteRefusePanel extends StatelessWidget {
  const PartnerInviteRefusePanel({
    super.key,
    required this.scene,
    required this.bottom,
    required this.onKeep,
    required this.onRefuse,
  });

  final PartnerInviteScene scene;
  final double bottom;
  final VoidCallback onKeep;
  final VoidCallback onRefuse;

  static const double _disc = 56;
  static const double _height = 56;
  static const double _radius = 22;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final error = scene.error;
    final isBusy = scene.isBusy;
    return PartnerInviteSheet(
      label: scene.copy.refuseTitle,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 27, 16, bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              spacing: 14,
              children: [
                ExcludeSemantics(
                  child: SpotDisc(
                    seat: scene.invitee,
                    size: _disc,
                    hasEntrance: false,
                    isFlat: true,
                  ),
                ),
                Expanded(child: _question(palette, error)),
              ],
            ),
            const SizedBox(height: 46),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  flex: 20,
                  child: WaitingRingButton(
                    key: const Key('partner-invite-keep'),
                    label: 'Voltar',
                    kind: WaitingRingButtonKind.solid,
                    height: _height,
                    radius: _radius,
                    textSize: 15.5,
                    onTap: isBusy ? null : onKeep,
                  ),
                ),
                Expanded(
                  flex: 27,
                  child: WaitingRingButton(
                    key: const Key('partner-invite-refuse'),
                    label: isBusy
                        ? 'Recusando'
                        : error == null
                        ? 'Recusar convite'
                        : 'Tentar de novo',
                    kind: WaitingRingButtonKind.dangerTint,
                    height: _height,
                    radius: _radius,
                    textSize: 15.5,
                    isBusy: isBusy,
                    onTap: isBusy ? null : onRefuse,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _question(SpotPalette palette, PartnerInviteError? error) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Semantics(
        header: true,
        child: Text(
          scene.copy.refuseTitle,
          style: SpotText.sora(
            20,
            weight: FontWeight.w800,
            color: palette.text,
            spacing: -0.7,
            line: 25,
          ),
        ),
      ),
      Semantics(
        liveRegion: error != null,
        child: Text(
          error?.message ?? PartnerInviteCopy.refuseNote,
          style: SpotText.sora(
            14,
            weight: error == null ? FontWeight.w500 : FontWeight.w700,
            color: error == null
                ? PartnerInviteLook.reading(palette)
                : palette.error,
            spacing: -0.2,
            line: 20,
          ),
        ),
      ),
    ],
  );
}
