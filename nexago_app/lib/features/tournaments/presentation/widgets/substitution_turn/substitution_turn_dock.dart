import 'package:flutter/material.dart';

import '../../../domain/substitution_turn/substitution_turn_scene.dart';
import '../partner_invite_seat/partner_invite_look.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import 'substitution_turn_look.dart';

/// As ações no pé: a principal e, em cima dela, o que é de apoio.
class SubstitutionTurnDock extends StatelessWidget {
  const SubstitutionTurnDock({
    super.key,
    required this.scene,
    required this.onAction,
    required this.onAskCancel,
  });

  final SubstitutionTurnScene scene;
  final ValueChanged<SubstitutionTurnAction> onAction;
  final VoidCallback onAskCancel;

  static const double _gap = 6;

  /// Do tampo às ações.
  static double topGap(SubstitutionTurnScene scene) =>
      _hasSupport(scene) ? 4 : 26;

  static bool _hasSupport(SubstitutionTurnScene scene) =>
      scene.canAct || scene.secondary != null;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_hasSupport(scene)) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: SubstitutionTurnLook.minTarget,
            ),
            child: scene.canAct ? _waiting(palette) : _ended(palette),
          ),
          const SizedBox(height: _gap),
        ],
        SizedBox(width: double.infinity, child: _primary()),
      ],
    );
  }

  Widget _primary() {
    final action = scene.primary;
    return Semantics(
      liveRegion: scene.isSending || scene.isSent,
      child: WaitingRingButton(
        key: const Key('turn-primary'),
        label: scene.primaryLabel,
        kind: action == SubstitutionTurnAction.back
            ? WaitingRingButtonKind.solid
            : WaitingRingButtonKind.accent,
        height: PartnerInviteLook.buttonHeight,
        radius: PartnerInviteLook.buttonRadius,
        textSize: 17,
        glyph: _glyph,
        isBusy: scene.isSending,
        onTap: scene.isSending
            ? null
            : scene.isSent
            // O aviso fica de pé um instante, sem apagar e sem mandar outro.
            ? _nothing
            : () => onAction(action),
      ),
    );
  }

  static void _nothing() {}

  SpotGlyph? get _glyph {
    if (scene.isSent) return SpotGlyph.check;
    return switch (scene.primary) {
      SubstitutionTurnAction.remind => SpotGlyph.bell,
      SubstitutionTurnAction.message => SpotGlyph.share,
      SubstitutionTurnAction.another => SpotGlyph.plus,
      _ => null,
    };
  }

  Widget _waiting(SpotPalette palette) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        flex: 5,
        child: scene.nextReminder == null
            ? _Link(
                key: const Key('turn-message'),
                label: SubstitutionTurnAction.message.label,
                glyph: SpotGlyph.share,
                color: palette.text,
                onTap: () => onAction(SubstitutionTurnAction.message),
              )
            : _Reminded(next: scene.nextReminder!),
      ),
      Flexible(
        flex: 3,
        child: _Link(
          key: const Key('turn-ask-cancel'),
          label: 'Cancelar troca',
          color: palette.quiet,
          onTap: onAskCancel,
        ),
      ),
    ],
  );

  Widget _ended(SpotPalette palette) {
    final action = scene.secondary;
    if (action == null) return const SizedBox.shrink();
    return Center(
      heightFactor: 1,
      child: _Link(
        key: const Key('turn-secondary'),
        label: action.label,
        color: palette.text,
        onTap: () => onAction(action),
      ),
    );
  }
}

/// Uma ação em texto.
class _Link extends StatelessWidget {
  const _Link({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
    this.glyph,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final SpotGlyph? glyph;

  @override
  Widget build(BuildContext context) => SpotPressable(
    label: label,
    onTap: onTap,
    radius: 16,
    child: Container(
      constraints: const BoxConstraints(
        minHeight: SubstitutionTurnLook.minTarget,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 9,
        children: [
          if (glyph case final glyph?)
            SpotIcon(glyph, size: 20, color: color, stroke: 2.2),
          Flexible(
            child: PartnerSeatFitText(
              label,
              style: SpotText.sora(14, color: color, spacing: -0.35, line: 20),
            ),
          ),
        ],
      ),
    ),
  );
}

/// O lembrete que já foi, e quando dá para mandar outro.
class _Reminded extends StatelessWidget {
  const _Reminded({required this.next});

  final String next;

  static const String _title = 'Lembrete enviado';

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: '$_title. $next',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(left: 6, right: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            SpotIcon(
              SpotGlyph.check,
              size: 22,
              color: palette.pending,
              stroke: 2.6,
            ),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  PartnerSeatFitText(
                    _title,
                    alignment: Alignment.centerLeft,
                    style: SpotText.sora(
                      14,
                      color: palette.text,
                      spacing: -0.35,
                      line: 18,
                    ),
                  ),
                  Text(
                    next,
                    style: SpotText.sora(
                      12.5,
                      weight: FontWeight.w500,
                      color: palette.support,
                      spacing: -0.25,
                      line: 17,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
