import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'waiting_ring_look.dart';

enum WaitingRingButtonKind {
  /// Deixa tudo como está.
  quiet,

  /// Desfaz o convite.
  danger,

  /// Tenta outra vez.
  solid,
}

/// Um dos botões dentro da vaga.
class WaitingRingButton extends StatelessWidget {
  const WaitingRingButton({
    super.key,
    required this.label,
    required this.kind,
    required this.onTap,
    this.isBusy = false,
  });

  final String label;
  final WaitingRingButtonKind kind;

  /// `null` com tudo travado.
  final VoidCallback? onTap;

  /// O arco gira aqui dentro; o botão não apaga.
  final bool isBusy;

  static const double _radius = 20;
  static const double _height = 52;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final ink = _ink(palette);
    return Opacity(
      opacity: onTap == null && !isBusy ? SpotLook.lockedOpacity : 1,
      child: SpotPressable(
        label: label,
        onTap: onTap,
        radius: _radius,
        child: Container(
          constraints: const BoxConstraints(minHeight: _height),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundDecoration: kind == WaitingRingButtonKind.quiet
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(_radius),
                  border: Border.all(color: palette.glassEdge),
                )
              : null,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_radius),
            gradient: _fill(palette),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              if (isBusy)
                SpotSpinner(size: 20, stroke: 2.6, color: ink, sweep: 0.62),
              Flexible(
                child: PartnerSeatFitText(
                  label,
                  style: SpotText.sora(
                    15,
                    weight: kind == WaitingRingButtonKind.quiet
                        ? FontWeight.w700
                        : FontWeight.w800,
                    color: ink,
                    spacing: -0.4,
                    line: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _ink(SpotPalette palette) => switch (kind) {
    WaitingRingButtonKind.quiet => palette.text,
    WaitingRingButtonKind.danger => WaitingRingLook.onDanger,
    WaitingRingButtonKind.solid =>
      palette.isDark ? SpotLook.ink : AppColors.white,
  };

  LinearGradient _fill(SpotPalette palette) => switch (kind) {
    WaitingRingButtonKind.quiet => SpotPalette.down(palette.glass),
    WaitingRingButtonKind.danger => WaitingRingLook.danger,
    WaitingRingButtonKind.solid => SpotPalette.down([
      palette.text,
      palette.text,
    ]),
  };
}
