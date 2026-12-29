import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_look.dart';

/// "Quem joga com você?", enquanto há espaço e nada foi buscado.
class PartnerSeatTitle extends StatelessWidget {
  const PartnerSeatTitle({
    super.key,
    required this.copy,
    required this.subtitle,
    required this.isShown,
  });

  final PartnerSeatCopy copy;
  final String? subtitle;
  final bool isShown;

  static const double _drop = -16;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final motion = SpotLook.motion(context, SpotLook.light);
    return AnimatedPositioned(
      duration: motion,
      curve: SpotLook.curve,
      left: SpotLook.textInset,
      right: SpotLook.textInset,
      top: isShown ? 0 : _drop,
      child: ExcludeSemantics(
        excluding: !isShown,
        child: AnimatedOpacity(
          opacity: isShown ? 1 : 0,
          duration: motion,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: PartnerSeatLook.maxTextScale,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Semantics(
                  header: true,
                  child: PartnerSeatFitText(
                    copy.title,
                    alignment: Alignment.centerLeft,
                    smallest: 0.64,
                    style: SpotText.sora(
                      27,
                      weight: FontWeight.w800,
                      color: palette.text,
                      spacing: -1.1,
                      line: 36,
                    ),
                  ),
                ),
                if (subtitle case final subtitle?)
                  PartnerSeatFitText(
                    subtitle,
                    alignment: Alignment.centerLeft,
                    style: SpotText.sora(
                      13,
                      weight: FontWeight.w500,
                      color: palette.support,
                      spacing: -0.15,
                      line: 18,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
