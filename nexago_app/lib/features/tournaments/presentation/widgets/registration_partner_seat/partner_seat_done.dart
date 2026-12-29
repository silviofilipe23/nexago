import 'package:flutter/material.dart';

import '../../../../friendly_match/presentation/widgets/hub_ticket/ticket_balanced_text.dart';
import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';

/// "Convite enviado para Mari.", embaixo da vaga em âmbar.
class PartnerSeatDone extends StatelessWidget {
  const PartnerSeatDone({
    super.key,
    required this.sent,
    required this.onContinue,
  });

  final PartnerSeatSent sent;
  final VoidCallback onContinue;

  static const Duration _delay = Duration(milliseconds: 80);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return SpotEntrance(
      duration: SpotLook.merge,
      delay: _delay,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          children: [
            Semantics(
              container: true,
              liveRegion: true,
              child: Column(
                spacing: 8,
                children: [
                  _Balanced(
                    sent.title,
                    style: SpotText.sora(
                      26,
                      weight: FontWeight.w800,
                      color: palette.text,
                      spacing: -1,
                      line: 32,
                    ),
                  ),
                  _Balanced(
                    sent.body,
                    style: SpotText.sora(
                      14.5,
                      weight: FontWeight.w500,
                      color: _bodyColor(palette),
                      spacing: -0.25,
                      line: 21,
                    ),
                  ),
                ],
              ),
            ),
            if (sent.needsReading) ...[
              const SizedBox(height: 22),
              _button(palette),
            ],
          ],
        ),
      ),
    );
  }

  Color _bodyColor(SpotPalette palette) {
    if (!sent.needsReading) return palette.support;
    return palette.isDark ? const Color(0xFFF7DC8C) : palette.pending;
  }

  Widget _button(SpotPalette palette) => SpotPressable(
    key: const Key('partner-seat-continue'),
    label: 'Entendi',
    onTap: onContinue,
    child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: palette.text,
      ),
      child: Text(
        'Entendi',
        style: SpotText.sora(
          16,
          weight: FontWeight.w800,
          color: palette.isDark ? SpotLook.ink : Colors.white,
          spacing: -0.4,
          line: 24,
        ),
      ),
    ),
  );
}

/// Texto centralizado em linhas de comprimento parecido.
class _Balanced extends StatelessWidget {
  const _Balanced(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: TicketBalancedText.widthFor(
          context,
          text: text,
          style: style,
          available: box.maxWidth,
        ),
      ),
      child: Text(text, textAlign: TextAlign.center, style: style),
    ),
  );
}
