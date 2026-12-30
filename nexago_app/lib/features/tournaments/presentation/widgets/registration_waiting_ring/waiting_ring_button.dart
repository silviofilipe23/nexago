import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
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

  /// A ação da tela.
  accent,

  /// A ação que ainda espera alguma coisa. Segue tocável, para dizer o quê.
  muted,

  /// Desfaz, sem ser o botão mais forte dos dois.
  dangerTint,
}

/// Um dos botões dentro da vaga.
class WaitingRingButton extends StatelessWidget {
  const WaitingRingButton({
    super.key,
    required this.label,
    required this.kind,
    required this.onTap,
    this.isBusy = false,
    this.height = _height,
    this.radius = _radius,
    this.textSize = _textSize,
    this.glyph,
  });

  final String label;
  final WaitingRingButtonKind kind;

  /// `null` com tudo travado.
  final VoidCallback? onTap;

  /// O arco gira aqui dentro; o botão não apaga.
  final bool isBusy;
  final double height;
  final double radius;
  final double textSize;

  /// O desenho antes do texto.
  final SpotGlyph? glyph;

  static const double _radius = 20;
  static const double _height = 52;
  static const double _textSize = 15;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final ink = _ink(palette);
    return Opacity(
      opacity: onTap == null && !isBusy ? SpotLook.lockedOpacity : 1,
      child: SpotPressable(
        label: label,
        onTap: onTap,
        radius: radius,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundDecoration: switch (_edge(palette)) {
            final edge? => BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: edge,
            ),
            null => null,
          },
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: _fill(palette),
            boxShadow: kind == WaitingRingButtonKind.accent
                ? WaitingRingLook.accentGlow
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              if (isBusy)
                SpotSpinner(size: 20, stroke: 2.6, color: ink, sweep: 0.62)
              else if (glyph case final glyph?)
                SpotIcon(glyph, size: 22, color: ink, stroke: 2.3),
              Flexible(
                child: PartnerSeatFitText(
                  label,
                  style: SpotText.sora(
                    textSize,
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

  Border? _edge(SpotPalette palette) => switch (kind) {
    WaitingRingButtonKind.quiet ||
    WaitingRingButtonKind.muted => Border.all(color: palette.glassEdge),
    WaitingRingButtonKind.dangerTint => Border.all(
      color: palette.error.withValues(alpha: 0.55),
      width: 1.5,
    ),
    _ => null,
  };

  Color _ink(SpotPalette palette) => switch (kind) {
    WaitingRingButtonKind.quiet => palette.text,
    WaitingRingButtonKind.danger => WaitingRingLook.onDanger,
    WaitingRingButtonKind.solid =>
      palette.isDark ? SpotLook.ink : AppColors.white,
    WaitingRingButtonKind.accent => SpotLook.ink,
    WaitingRingButtonKind.muted => palette.support,
    WaitingRingButtonKind.dangerTint => palette.error,
  };

  LinearGradient _fill(SpotPalette palette) => switch (kind) {
    WaitingRingButtonKind.quiet => SpotPalette.down(palette.glass),
    WaitingRingButtonKind.danger => WaitingRingLook.danger,
    WaitingRingButtonKind.solid => SpotPalette.down([
      palette.text,
      palette.text,
    ]),
    WaitingRingButtonKind.accent => PartnerSeatLook.action,
    WaitingRingButtonKind.muted => SpotPalette.down(palette.plate),
    WaitingRingButtonKind.dangerTint => SpotPalette.down([
      palette.error.withValues(alpha: 0.12),
      palette.error.withValues(alpha: 0.12),
    ]),
  };
}
