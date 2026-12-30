import 'package:flutter/material.dart';

import '../../../domain/substitution_turn/substitution_turn_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'substitution_turn_look.dart';

/// O que se sabe da resposta, ao lado do anel: quem viu, quando e quanto
/// resta. Acabada a espera, por que a troca não aconteceu.
class SubstitutionTurnStatusText extends StatelessWidget {
  const SubstitutionTurnStatusText({super.key, required this.scene});

  final SubstitutionTurnScene scene;

  /// Quanto o texto passa da altura do encaixe na fonte do aparelho.
  static double overflowFor(BuildContext context) =>
      SubstitutionTurnPlan.tongueText.height *
      (SpotLook.systemScale(context) - 1).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final isWaiting = scene.stage.isWaiting;
    final (:title, :note) = scene.copy.status;
    final isShort = isWaiting && !title.contains('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          header: true,
          label: '$title. $note'.replaceAll('\n', ' '),
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in title.split('\n'))
                PartnerSeatFitText(
                  line,
                  alignment: Alignment.centerLeft,
                  smallest: 0.6,
                  style: SpotText.sora(
                    isShort ? 27 : 23,
                    weight: FontWeight.w800,
                    color: palette.text,
                    spacing: -1.1,
                    line: isShort ? 31 : 25,
                  ),
                ),
              const SizedBox(height: 3),
              Text(note, style: _support(palette)),
            ],
          ),
        ),
        if (!isWaiting) const SizedBox(height: 3),
        if (isWaiting) ...[
          const SizedBox(height: 7),
          // O anel já é lido como prazo.
          ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PartnerSeatFitText(
                  scene.time.label,
                  alignment: Alignment.centerLeft,
                  style: SpotText.sora(
                    28,
                    weight: FontWeight.w800,
                    color: palette.pending,
                    spacing: -1.2,
                    line: 31,
                  ),
                ),
                Text('para responder', style: _support(palette)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Quem jogaria, enquanto a peça está virada.
class SubstitutionTurnPreviewText extends StatelessWidget {
  const SubstitutionTurnPreviewText({super.key, required this.title});

  final String title;

  static const String note = 'Só uma prévia.\nNada mudou.';

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: '$title. $note'.replaceAll('\n', ' '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Text(
            title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: SpotText.sora(
              22,
              weight: FontWeight.w800,
              color: palette.text,
              spacing: -0.9,
              line: 26,
            ),
          ),
          Text(note, style: _support(palette)),
        ],
      ),
    );
  }
}

TextStyle _support(SpotPalette palette) => SpotText.sora(
  13,
  weight: FontWeight.w500,
  color: SubstitutionTurnLook.note(palette),
  spacing: -0.25,
  line: 18,
);
