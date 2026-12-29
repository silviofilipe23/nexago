import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_spot.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_look.dart';

/// O nome embaixo do lugar e, na segunda linha, a nota ou a parte de cada um.
class PartnerSeatCaption extends StatelessWidget {
  const PartnerSeatCaption({
    super.key,
    required this.seat,
    required this.shareLabel,
    required this.isSmall,
    required this.isShown,
  });

  final PartnerSeat seat;
  final String? shareLabel;

  /// Um de vários lugares lado a lado.
  final bool isSmall;
  final bool isShown;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return IgnorePointer(
      // O disco já diz quem é e como está.
      child: ExcludeSemantics(
        child: AnimatedOpacity(
          opacity: isShown ? 1 : 0,
          duration: SpotLook.motion(context, SpotLook.light),
          child: OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PartnerSeatFitText(
                  seat.name,
                  style: SpotText.sora(
                    isSmall ? 13 : 16,
                    color: palette.text,
                    spacing: -0.4,
                    line: 20,
                  ),
                ),
                ?_second(palette),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget? _second(SpotPalette palette) {
    final note = seat.note;
    if (note != null) {
      return PartnerSeatFitText(
        note,
        style: SpotText.sora(
          isSmall ? 11.5 : 12.5,
          weight: FontWeight.w600,
          color: _noteColor(palette),
          spacing: -0.1,
          line: 18,
        ),
      );
    }
    final share = shareLabel;
    if (share == null) return null;
    return PartnerSeatFitText(
      share,
      style: SpotText.sora(
        14.5,
        weight: FontWeight.w600,
        color: PartnerSeatLook.value(palette),
        spacing: -0.4,
        line: 19,
      ),
    );
  }

  Color _noteColor(SpotPalette palette) => switch (seat.kind) {
    PartnerSeatKind.taken => palette.support,
    PartnerSeatKind.pending || PartnerSeatKind.sent => palette.pending,
    PartnerSeatKind.open || PartnerSeatKind.chosen => palette.accent,
  };
}
