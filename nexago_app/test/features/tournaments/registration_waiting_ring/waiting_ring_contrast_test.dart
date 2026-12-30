import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/tournaments/domain/registration_waiting_ring/waiting_ring_copy.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_partner_seat/partner_seat_look.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_look.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_waiting_ring/waiting_ring_look.dart';

import '../../../core/theme/state_tone_contrast.dart';

const _text = 4.5;
const _graphic = 3.0;

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('a espera é legível no tema ${brightness.name}', (
      tester,
    ) async {
      late SpotPalette palette;
      late Color canvas;
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          home: Builder(
            builder: (context) {
              palette = SpotPalette.of(context);
              canvas = context.themeColors.canvas;
              return const SizedBox();
            },
          ),
        ),
      );
      Color over(Color top, Color bottom) => Color.alphaBlend(top, bottom);
      WaitingRingTone tone(WaitingRingStage stage) => WaitingRingTone.of(
        palette,
        stage: stage,
        isLow: false,
        isDim: false,
        isJoined: false,
      );
      List<Color> caseIn(WaitingRingStage stage) => [
        for (final fill in palette.caseFill) ...[
          fill,
          over(tone(stage).glow, fill),
        ],
      ];
      final waiting = caseIn(WaitingRingStage.waiting);
      final foot = [palette.caseFill[1], palette.caseFill[2]];
      final value = PartnerSeatLook.value(palette);
      final lowPill = over(
        PartnerSeatLook.amber.withValues(alpha: 0.16),
        over(tone(WaitingRingStage.waiting).halo, canvas),
      );
      final cases = <String, (Color, List<Color>, double)>{
        'selo da vaga': (palette.pending, waiting, _text),
        'nome e valor': (value, waiting, _text),
        'tempo na plaquinha': (palette.pending, [palette.recess], _text),
        'tempo na plaquinha acesa': (
          PartnerSeatLook.onAmber,
          [PartnerSeatLook.amber],
          _text,
        ),
        'gomo aceso': (
          WaitingRingLook.lit(palette, isDim: false),
          [palette.recess],
          _graphic,
        ),
        'validade no passo': (palette.pending, foot, _text),
        'passo que já andou': (WaitingRingLook.doneNote(palette), foot, _text),
        'passo que abre agora': (palette.accent, foot, _text),
        'erro': (palette.error, foot, _text),
        'botão de cancelar': (
          WaitingRingLook.onDanger,
          WaitingRingLook.danger.colors,
          _text,
        ),
        'avisos': (WaitingRingLook.notice(palette), [canvas], _text),
        'pílula com pouco tempo': (
          WaitingRingLook.onAmberTint(palette),
          [lowPill],
          _text,
        ),
        'cancelar na barra': (value, WaitingRingLook.dock(palette), _text),
        'continuar na barra': (
          palette.text,
          [
            ...WaitingRingLook.dock(palette),
            ...WaitingRingLook.dockRaised(palette),
          ],
          _text,
        ),
        'selo do aceite': (WaitingRingLook.onGreen, [AppColors.win], _text),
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
