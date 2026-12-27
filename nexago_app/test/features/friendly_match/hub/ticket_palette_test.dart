import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_palette.dart';

/// Texto sobre papel com 4,5:1 ou mais, nos dois temas.
void main() {
  double contrast(Color ink, Color paper) {
    final a = Color.alphaBlend(ink, paper).computeLuminance() + 0.05;
    final b = paper.computeLuminance() + 0.05;
    return a > b ? a / b : b / a;
  }

  for (final brightness in Brightness.values) {
    final colors = AppThemeColors.ofBrightness(brightness);
    final body = colors.ticketBody;
    Color over(Color fill, [Color? paper]) =>
        Color.alphaBlend(fill, paper ?? body);

    void readable(String what, Color ink, Color paper) => expect(
          contrast(ink, paper),
          greaterThanOrEqualTo(4.5),
          reason: '$what, ${brightness.name}',
        );

    test('estado, data e local leem no canhoto (${brightness.name})', () {
      for (final tone in InviteTicketTone.values) {
        for (final paper in colors.ticketStub) {
          readable('estado ${tone.name}', colors.ticketTone(tone), paper);
          // A luz é mais forte embaixo da nota lateral, no canto.
          final lit = over(TicketGlow.of(tone), paper);
          readable('nota ${tone.name}', colors.ticketSoft, lit);
          readable('hora ${tone.name}', colors.ticketHero, lit);
        }
        readable(
          'histórico ${tone.name}',
          colors.ticketQuietTone(tone),
          colors.ticketMini,
        );
      }
    });

    test('textos do corpo leem no papel (${brightness.name})', () {
      readable('nome', colors.ticketInk, body);
      readable('apoio', colors.ticketSoft, body);
      readable('objetivo', colors.ticketMuted, body);
      readable('compatibilidade', colors.ticketAmber, body);
      readable('recado', colors.ticketMessageInk, over(colors.ticketMessage));
      readable('recusar', colors.ticketInk, over(colors.ticketNeutralButton));
      readable('sugerir', colors.ticketInfoInk, over(colors.ticketInfoButton));
      final panel = over(colors.ticketConfirmPanel);
      readable('confirmação', colors.ticketConfirmBody, panel);
      readable('recusou', colors.ticketQuietFaceInk, colors.ticketQuietFace);
      final stub = over(colors.ticketMiniStub, colors.ticketMini);
      readable('dia do histórico', colors.ticketMuted, stub);
    });
  }

  test('fundos cheios leem em qualquer tema', () {
    for (final fill in TicketSolid.brand) {
      expect(contrast(TicketSolid.onBrand, fill), greaterThan(4.5));
    }
    expect(
      contrast(TicketSolid.onUrgency, TicketSolid.urgency),
      greaterThan(4.5),
    );
    for (final [light, dark] in TicketFaceTint.tints) {
      expect(contrast(TicketFaceTint.ink, light), greaterThan(4.5));
      expect(contrast(TicketFaceTint.ink, dark), greaterThan(4.5));
    }
  });

  test('cada pessoa tem sempre o mesmo tom', () {
    const people = ['duda', 'leo', 'nanda', 'caio', 'bia', 'rafa'];

    expect(TicketFaceTint.of('duda'), same(TicketFaceTint.of('duda')));
    expect(people.map(TicketFaceTint.of).toSet(), hasLength(people.length));
    expect(TicketFaceTint.of(''), isNotEmpty);
  });
}
