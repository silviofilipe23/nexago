import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_look.dart';
import 'partner_swap_look.dart';

enum PartnerSwapButtonKind {
  /// A ação da tela.
  accent,
  quiet,

  /// Desfaz.
  danger,

  /// Só confirma o que foi escolhido.
  solid,
}

/// Um botão da troca: com [note] ele ganha a segunda linha, e o texto encosta
/// na esquerda.
class PartnerSwapButton extends StatelessWidget {
  const PartnerSwapButton({
    super.key,
    required this.label,
    required this.onTap,
    this.kind = PartnerSwapButtonKind.accent,
    this.note,
    this.leading,
    this.trailing,
    this.isBusy = false,
    this.height = PartnerSwapLook.buttonHeight,
    this.textSize = 17,
  });

  final String label;

  /// `null` com tudo travado.
  final VoidCallback? onTap;
  final PartnerSwapButtonKind kind;
  final String? note;
  final SpotGlyph? leading;
  final SpotGlyph? trailing;

  /// O arco gira aqui dentro; o botão não apaga.
  final bool isBusy;
  final double height;
  final double textSize;

  bool get _isWide => trailing != null || note != null;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final ink = _ink(palette);
    return Opacity(
      opacity: onTap == null && !isBusy ? SpotLook.lockedOpacity : 1,
      child: SpotPressable(
        label: [label, ?note].join('. '),
        onTap: isBusy ? null : onTap,
        radius: PartnerSwapLook.buttonRadius,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          padding: EdgeInsets.symmetric(
            horizontal: _isWide ? 20 : 12,
            vertical: 8,
          ),
          foregroundDecoration: kind == PartnerSwapButtonKind.quiet
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    PartnerSwapLook.buttonRadius,
                  ),
                  border: Border.all(color: palette.glassEdge),
                )
              : null,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PartnerSwapLook.buttonRadius),
            gradient: _fill(palette),
            boxShadow: kind == PartnerSwapButtonKind.accent
                ? WaitingRingLook.accentGlow
                : null,
          ),
          child: Row(
            mainAxisAlignment: _isWide
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.center,
            spacing: 8,
            children: [
              if (isBusy && !_isWide)
                SpotSpinner(size: 20, stroke: 2.6, color: ink, sweep: 0.62)
              else if (leading case final glyph?)
                SpotIcon(glyph, size: 20, color: ink, stroke: 2.3),
              Flexible(child: _texts(ink)),
              if (_isWide)
                isBusy
                    ? SpotSpinner(size: 24, stroke: 3, color: ink, sweep: 0.62)
                    : switch (trailing) {
                        final glyph? => SpotIcon(
                          glyph,
                          size: 25,
                          color: ink,
                          stroke: 2.2,
                        ),
                        null => const SizedBox.shrink(),
                      },
            ],
          ),
        ),
      ),
    );
  }

  Widget _texts(Color ink) {
    final alignment = _isWide ? Alignment.centerLeft : Alignment.center;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: _isWide
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        PartnerSeatFitText(
          label,
          alignment: alignment,
          style: SpotText.sora(
            textSize,
            weight: kind == PartnerSwapButtonKind.quiet
                ? FontWeight.w700
                : FontWeight.w800,
            color: ink,
            spacing: textSize * -0.028,
            line: textSize + 4,
          ),
        ),
        if (note case final note?)
          PartnerSeatFitText(
            note,
            alignment: alignment,
            style: SpotText.sora(
              12.5,
              weight: FontWeight.w600,
              color: ink,
              spacing: -0.25,
              line: 17,
            ),
          ),
      ],
    );
  }

  Color _ink(SpotPalette palette) => switch (kind) {
    PartnerSwapButtonKind.accent => SpotLook.ink,
    PartnerSwapButtonKind.quiet => palette.text,
    PartnerSwapButtonKind.danger => WaitingRingLook.onDanger,
    PartnerSwapButtonKind.solid =>
      palette.isDark ? SpotLook.ink : AppColors.white,
  };

  LinearGradient _fill(SpotPalette palette) => switch (kind) {
    PartnerSwapButtonKind.accent => PartnerSeatLook.action,
    PartnerSwapButtonKind.quiet => SpotPalette.down(palette.glass),
    PartnerSwapButtonKind.danger => WaitingRingLook.danger,
    PartnerSwapButtonKind.solid => SpotPalette.down([
      palette.text,
      palette.text,
    ]),
  };
}
