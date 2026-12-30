import 'package:flutter/material.dart';

import '../../../domain/substitution_turn/substitution_turn_copy.dart';
import '../../../domain/substitution_turn/substitution_turn_scene.dart';
import '../partner_invite_seat/partner_invite_look.dart';
import '../partner_invite_seat/partner_invite_term_panel.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import 'substitution_turn_look.dart';

/// "Cancelar a troca?", por cima da tela.
class SubstitutionTurnCancelPanel extends StatelessWidget {
  const SubstitutionTurnCancelPanel({
    super.key,
    required this.scene,
    required this.inset,
    required this.bottom,
    required this.onKeep,
    required this.onCancel,
  });

  final SubstitutionTurnScene scene;

  /// A folga de cada lado da coluna, no tablet.
  final double inset;

  /// A folga até o pé da tela.
  final double bottom;
  final VoidCallback onKeep;
  final VoidCallback onCancel;

  static const List<Color> _scrim = [Color(0x59020203), Color(0xB8020203)];

  bool get _isBusy => scene.progress.isCancelling;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: SpotEntrance(
          duration: SubstitutionTurnLook.fade,
          builder: (_, t, child) => Opacity(opacity: t, child: child),
          child: Semantics(
            button: true,
            enabled: !_isBusy,
            label: 'Voltar sem cancelar',
            child: GestureDetector(
              key: const Key('turn-cancel-scrim'),
              behavior: HitTestBehavior.opaque,
              onTap: _isBusy ? null : onKeep,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: _scrim,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: inset,
        right: inset,
        bottom: 0,
        child: PartnerInviteSheet(
          label: SubstitutionTurnCopy.cancelTitle,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 28, 16, bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _question(SpotPalette.of(context)),
                ),
                const SizedBox(height: 46),
                _buttons(),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _question(SpotPalette palette) {
    final error = scene.progress.cancelError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Semantics(
          header: true,
          child: Text(
            SubstitutionTurnCopy.cancelTitle,
            style: SpotText.sora(
              24,
              weight: FontWeight.w800,
              color: palette.text,
              spacing: -0.9,
              line: 30,
            ),
          ),
        ),
        Semantics(
          liveRegion: error != null,
          child: Text(
            error ?? scene.copy.cancelNote,
            style: SpotText.sora(
              15,
              weight: error == null ? FontWeight.w500 : FontWeight.w700,
              color: error == null
                  ? PartnerInviteLook.reading(palette)
                  : palette.error,
              spacing: -0.25,
              line: 21,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buttons() => Row(
    spacing: 10,
    children: [
      Expanded(
        child: WaitingRingButton(
          key: const Key('turn-keep'),
          label: 'Manter troca',
          kind: WaitingRingButtonKind.solid,
          height: PartnerInviteLook.buttonHeight,
          radius: PartnerInviteLook.buttonRadius,
          textSize: 16,
          onTap: _isBusy ? null : onKeep,
        ),
      ),
      Expanded(
        child: WaitingRingButton(
          key: const Key('turn-cancel'),
          label: _isBusy
              ? 'Cancelando'
              : scene.progress.cancelError == null
              ? 'Cancelar troca'
              : 'Tentar de novo',
          kind: WaitingRingButtonKind.dangerTint,
          height: PartnerInviteLook.buttonHeight,
          radius: PartnerInviteLook.buttonRadius,
          textSize: 16,
          isBusy: _isBusy,
          onTap: _isBusy ? null : onCancel,
        ),
      ),
    ],
  );
}
