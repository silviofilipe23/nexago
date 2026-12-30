import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/partner_invite_seat/partner_invite_look.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_partner_seat/partner_seat_look.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_look.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_waiting_ring/waiting_ring_look.dart';

import '../../../core/theme/state_tone_contrast.dart';

const _text = 4.5;
const _graphic = 3.0;

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('o convite é legível no tema ${brightness.name}', (
      tester,
    ) async {
      late SpotPalette palette;
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          home: Builder(
            builder: (context) {
              palette = SpotPalette.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      // A luz nasce no meio do lugar e enfraquece: onde está o texto mais
      // próximo, a cerca de 110 de um raio de 320, chegam menos de dois terços.
      Color lit(PartnerInviteTone tone, [double share = 0.65]) {
        final glow = tone.glow(palette);
        return glow.withValues(alpha: glow.a * share);
      }

      final table = [
        for (final fill in PartnerInviteLook.table(palette)) ...[
          fill,
          for (final tone in PartnerInviteTone.values)
            Color.alphaBlend(lit(tone), fill),
        ],
      ];
      // O erro fica embaixo, a mais de 176: ali resta no máximo um terço.
      final lowTable = [
        for (final fill in PartnerInviteLook.table(palette)) ...[
          fill,
          for (final tone in PartnerInviteTone.values)
            Color.alphaBlend(lit(tone, 1 / 3), fill),
        ],
      ];
      final sheet = PartnerInviteLook.sheet(palette);
      final cases = <String, (Color, List<Color>, double)>{
        'título': (palette.text, table, _text),
        'apoio': (palette.support, table, _text),
        'nota do valor': (PartnerSeatLook.value(palette), table, _text),
        'prazo': (palette.pending, table, _text),
        'erro': (palette.error, lowTable, _text),
        'aviso do prazo': (WaitingRingLook.notice(palette), table, _text),
        'termo': (PartnerInviteLook.reading(palette), sheet, _text),
        'erro da recusa': (palette.error, sheet, _text),
        'botão apagado': (palette.support, palette.plate, _text),
        'recusar': (
          palette.error,
          [
            // O botão fica no pé do painel, já na cor de baixo.
            Color.alphaBlend(palette.error.withValues(alpha: 0.12), sheet.last),
          ],
          _text,
        ),
        'ação': (SpotLook.ink, PartnerSeatLook.action.colors, _text),
        'seta da calha': (
          PartnerInviteLook.chevron(palette),
          [palette.recess],
          _graphic,
        ),
        for (final tone in PartnerInviteTone.values)
          'lugar ${tone.name}': (
            tone.wellText(palette),
            tone.well(palette),
            _text,
          ),
      };
      for (final MapEntry(key: name, value: (ink, grounds, minimum))
          in cases.entries) {
        for (final ground in grounds) {
          expect(
            contrastRatio(ink, ground),
            greaterThanOrEqualTo(minimum),
            reason: '$name sobre $ground',
          );
        }
      }
    });
  }
}
