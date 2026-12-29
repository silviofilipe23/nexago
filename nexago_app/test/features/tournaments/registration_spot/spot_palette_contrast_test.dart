import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_spot/spot_look.dart';

import '../../../core/theme/state_tone_contrast.dart';

const _minimum = 4.5;

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('textos da vaga legíveis no tema ${brightness.name}', (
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

      final litCanvas = over(palette.halo, canvas);
      final caseFills = [
        for (final fill in palette.caseFill) ...[
          fill,
          over(palette.caseGlow, fill),
        ],
      ];
      final glass = [for (final fill in palette.glass) over(fill, canvas)];
      final cases = <String, (Color, List<Color>)>{
        'título': (palette.text, [canvas, litCanvas]),
        'passo': (palette.quiet, [canvas, litCanvas]),
        'selo': (palette.badge, [canvas]),
        'selo do convite': (palette.match, [canvas]),
        'apoio': (palette.support, [canvas, litCanvas, ...caseFills]),
        'nível': (palette.match, caseFills),
        'ação do estojo': (
          palette.accent,
          [palette.caseFill[1], palette.caseFill[2]],
        ),
        'a sua parte': (palette.accent, palette.plate),
        'a outra parte': (palette.quiet, [palette.recess]),
        'valor da outra parte': (palette.support, [palette.recess]),
        'promessa': (
          palette.text,
          [over(palette.strip, palette.caseFill.last)],
        ),
        'prazo': (palette.pending, [canvas]),
        'apoio do botão de guardar': (palette.support, glass),
        'erro no botão de guardar': (palette.error, glass),
        'botão principal': (
          SpotLook.ink,
          [AppColors.brand, const Color(0xFFFF7E36)],
        ),
      };
      for (final MapEntry(key: name, value: (ink, grounds)) in cases.entries) {
        for (final ground in grounds) {
          expect(
            contrastRatio(ink, ground),
            greaterThanOrEqualTo(_minimum),
            reason: '$name sobre $ground',
          );
        }
      }
    });
  }
}
