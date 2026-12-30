import 'package:flutter/material.dart';

import '../../../domain/partner_invite_seat/partner_invite_ending.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_look.dart';

/// Depois do aceite: quem entrou onde, e o que falta pagar.
class PartnerInviteEndingText extends StatelessWidget {
  const PartnerInviteEndingText({super.key, required this.ending});

  final PartnerInviteEnding ending;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final note = ending.note;
    final due = ending.due;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          liveRegion: true,
          child: PartnerSeatFitText(
            ending.title,
            alignment: Alignment.centerLeft,
            style: SpotText.sora(
              30,
              weight: FontWeight.w800,
              color: palette.text,
              spacing: -1.4,
              line: 38,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(ending.body, style: SpotText.support(palette, px: 14)),
        if (note != null) ...[
          const SizedBox(height: 24),
          Row(
            spacing: 8,
            children: [
              SpotIcon(
                SpotGlyph.check,
                size: 18,
                color: palette.match,
                stroke: 3,
              ),
              Expanded(
                child: Text(
                  note,
                  style: SpotText.sora(
                    15,
                    color: palette.text,
                    spacing: -0.35,
                    line: 20,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (due != null) ...[const SizedBox(height: 54), _Due(due: due)],
      ],
    );
  }
}

class _Due extends StatelessWidget {
  const _Due({required this.due});

  final PartnerInviteDue due;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final time = due.time;
    final share = due.share;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (time == null) ...[
          if (share != null) ...[
            _label(palette, 'Sua parte'),
            _figure(share, palette.text, 38),
          ],
          const SizedBox(height: 6),
        ] else ...[
          _clock(palette, time, share),
          const SizedBox(height: 14),
          ExcludeSemantics(child: _Bar(lit: due.segments)),
          const SizedBox(height: 14),
        ],
        Text(
          due.note,
          style: SpotText.sora(
            14,
            weight: FontWeight.w500,
            color: WaitingRingLook.notice(palette),
            spacing: -0.25,
            line: 20,
          ),
        ),
      ],
    );
  }

  Widget _clock(SpotPalette palette, String time, String? share) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 16,
    children: [
      Expanded(
        flex: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(palette, 'Para pagar'),
            _figure(time, palette.pending, 44),
          ],
        ),
      ),
      if (share != null)
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _label(palette, 'Sua parte'),
              // Os dois números na mesma linha de base.
              const SizedBox(height: 12),
              _figure(
                share,
                palette.text,
                24,
                alignment: Alignment.centerRight,
              ),
            ],
          ),
        ),
    ],
  );

  Widget _label(SpotPalette palette, String text) => Text(
    text,
    maxLines: 1,
    style: SpotText.sora(
      13,
      weight: FontWeight.w600,
      color: palette.support,
      spacing: -0.2,
      line: 17,
    ),
  );

  Widget _figure(
    String text,
    Color color,
    double size, {
    Alignment alignment = Alignment.centerLeft,
  }) => PartnerSeatFitText(
    text,
    alignment: alignment,
    smallest: 0.4,
    style: SpotText.sora(
      size,
      weight: FontWeight.w800,
      color: color,
      spacing: -0.05 * size,
      line: size < 30 ? size + 14 : size + 4,
    ),
  );
}

/// O prazo de pagar, um gomo por parte dele.
class _Bar extends StatelessWidget {
  const _Bar({required this.lit});

  final int lit;

  /// A barra espera os dois se juntarem.
  static const Duration _afterJoin = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return SpotRecess(
      radius: 999,
      depth: 1.5,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        child: SpotEntrance(
          duration: const Duration(milliseconds: 480),
          delay: _afterJoin,
          builder: (_, t, child) => ClipRect(clipper: _Reveal(t), child: child),
          child: Row(
            spacing: 3,
            children: [
              for (var i = 0; i < PartnerInviteDue.bar; i++)
                Expanded(
                  child: Container(
                    height: 14,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      color: i < lit
                          ? WaitingRingLook.lit(palette, isDim: false)
                          : WaitingRingLook.spent(palette),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reveal extends CustomClipper<Rect> {
  const _Reveal(this.t);

  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * t, size.height);

  @override
  bool shouldReclip(_Reveal old) => old.t != t;
}
