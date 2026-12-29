import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_palette.dart';

double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
  return la > lb ? la / lb : lb / la;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('texto legível em todo tom (${brightness.name})', (
      tester,
    ) async {
      final palettes = <HomePileTone, HomePilePalette>{};
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          home: Builder(
            builder: (context) {
              for (final tone in HomePileTone.values) {
                palettes[tone] = homePilePaletteOf(context, tone);
              }
              return const SizedBox();
            },
          ),
        ),
      );
      for (final MapEntry(key: tone, value: palette) in palettes.entries) {
        for (final surface in [palette.surface, palette.surfaceEdge]) {
          // Opaco: senão a conta de contraste não vale.
          expect(surface.a, 1);
          for (final ink in [
            palette.accent,
            palette.onSurface,
            palette.onSurfaceMuted,
          ]) {
            expect(
              _contrast(ink, surface),
              greaterThanOrEqualTo(4.5),
              reason: '$tone',
            );
          }
        }
      }
    });
  }
}
