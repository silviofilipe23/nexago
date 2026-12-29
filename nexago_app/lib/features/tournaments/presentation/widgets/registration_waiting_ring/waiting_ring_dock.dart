import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/registration_waiting_ring/waiting_ring_copy.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_action_mark.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'waiting_ring_look.dart';

/// A barra de ações, fixa no pé: continuar no app e, com o convite de pé,
/// cancelar.
class WaitingRingDock extends StatelessWidget {
  const WaitingRingDock({
    super.key,
    required this.onLeave,
    required this.onAskCancel,
  });

  /// `null` com tudo travado.
  final VoidCallback? onLeave;

  /// `null` quando não há o que cancelar por aqui.
  final VoidCallback? onAskCancel;

  static const double _height = 54;
  static const double _pad = 4;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final canCancel = onAskCancel != null;
    return CustomPaint(
      foregroundPainter: palette.edge(_height / 2, top: palette.glassEdge),
      child: Container(
        constraints: const BoxConstraints(minHeight: _height),
        padding: const EdgeInsets.all(_pad),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: SpotPalette.down(WaitingRingLook.dock(palette)),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withValues(
                alpha: palette.isDark ? 0.6 : 0.12,
              ),
              offset: const Offset(0, 10),
              blurRadius: 24,
            ),
          ],
        ),
        child: Row(
          children: [
            if (canCancel)
              Expanded(
                flex: 100,
                child: _DockAction(
                  key: const Key('waiting-ring-ask-cancel'),
                  label: WaitingRingCopy.cancel,
                  weight: FontWeight.w600,
                  color: PartnerSeatLook.value(palette),
                  onTap: onAskCancel,
                ),
              ),
            Expanded(
              flex: 115,
              child: _DockAction(
                key: const Key('waiting-ring-leave'),
                label: WaitingRingCopy.leave,
                weight: FontWeight.w700,
                color: palette.text,
                isRaised: canCancel,
                onTap: onLeave,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockAction extends StatelessWidget {
  const _DockAction({
    super.key,
    required this.label,
    required this.weight,
    required this.color,
    required this.onTap,
    this.isRaised = false,
  });

  final String label;
  final FontWeight weight;
  final Color color;
  final VoidCallback? onTap;
  final bool isRaised;

  static const double _height = 46;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Opacity(
      opacity: onTap == null ? SpotLook.lockedOpacity : 1,
      child: SpotPressable(
        label: label,
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: isRaised ? palette.edge(_height / 2) : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: _height),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: isRaised
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: SpotPalette.down(
                      WaitingRingLook.dockRaised(palette),
                    ),
                  )
                : null,
            child: PartnerSeatFitText(
              label,
              style: SpotText.sora(
                14,
                weight: weight,
                color: color,
                spacing: -0.35,
                line: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Garantir vaga pagando o valor integral", para quem já tem a inscrição.
class WaitingRingGuarantee extends StatelessWidget {
  const WaitingRingGuarantee({
    super.key,
    required this.note,
    required this.onTap,
  });

  final String note;
  final VoidCallback onTap;

  static const double _height = 60;
  static const Size _mark = Size(36, 22);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return SpotPressable(
      key: const Key('waiting-ring-guarantee'),
      label: '${WaitingRingCopy.guarantee}. $note',
      onTap: onTap,
      radius: SpotLook.actionRadius,
      child: CustomPaint(
        foregroundPainter: palette.edge(SpotLook.actionRadius),
        child: Container(
          constraints: const BoxConstraints(minHeight: _height),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SpotLook.actionRadius),
            gradient: SpotPalette.down([
              palette.caseFill.first,
              palette.caseFill[1],
            ]),
          ),
          child: Row(
            spacing: 12,
            children: [
              SizedBox.fromSize(
                size: _mark,
                child: FittedBox(
                  child: SpotSeatsMark(size: 2, color: palette.text),
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PartnerSeatFitText(
                      WaitingRingCopy.guarantee,
                      alignment: Alignment.centerLeft,
                      smallest: 0.6,
                      style: SpotText.sora(
                        13.5,
                        color: palette.text,
                        spacing: -0.5,
                        line: 19,
                      ),
                    ),
                    PartnerSeatFitText(
                      note,
                      alignment: Alignment.centerLeft,
                      smallest: 0.6,
                      style: SpotText.sora(
                        12,
                        weight: FontWeight.w500,
                        color: PartnerSeatLook.value(palette),
                        spacing: -0.2,
                        line: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
