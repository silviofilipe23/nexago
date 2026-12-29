import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_logic.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/notification_triage/triage_deck_geometry.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/notification_triage/triage_deck_palette.dart';

import 'notification_triage_test_support.dart';
import 'triage_deck_test_support.dart';

double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
  return la > lb ? la / lb : lb / la;
}

void main() {
  final deck = buildNotificationTriage(
    items: [...deckOfFour(), deckReview()],
    now: triageNow,
    session: const NotificationTriageSession(),
  ).deck;

  Future<Map<TriageCardKind, TriageDeckPalette>> palettes(
    WidgetTester tester,
    Brightness brightness,
  ) async {
    late Map<TriageCardKind, TriageDeckPalette> result;
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        home: Builder(
          builder: (context) {
            result = {
              for (final card in deck)
                card.kind: triageDeckPaletteOf(context, card),
            };
            return const SizedBox();
          },
        ),
      ),
    );
    return result;
  }

  for (final brightness in Brightness.values) {
    testWidgets('texto legível em toda profundidade à vista '
        '(${brightness.name})', (tester) async {
      final byKind = await palettes(tester, brightness);

      expect(byKind.keys, unorderedEquals(TriageCardKind.values));
      for (final MapEntry(key: kind, value: palette) in byKind.entries) {
        for (var depth = 0; depth < TriageDeckGeometry.visibleCount; depth++) {
          final veil = TriageDeckGeometry.levelAt(depth.toDouble()).veil;
          final surface = palette.veiled(palette.surface, veil);
          for (final ink in [palette.ink, palette.muted]) {
            expect(
              _contrast(palette.veiled(ink, veil), surface),
              greaterThanOrEqualTo(4.5),
              reason: '$kind a $depth',
            );
          }
          expect(
            _contrast(palette.veiled(palette.accent, veil), surface),
            greaterThanOrEqualTo(3),
            reason: 'ícone de $kind a $depth',
          );
        }
      }
    });

    testWidgets('os botões se leem (${brightness.name})', (tester) async {
      final byKind = await palettes(tester, brightness);

      for (final MapEntry(key: kind, value: palette) in byKind.entries) {
        final secondary = Color.alphaBlend(
          palette.secondaryFill,
          palette.surface,
        );
        expect(
          _contrast(palette.primaryInk, palette.primaryFill),
          greaterThanOrEqualTo(4.5),
          reason: '$kind',
        );
        expect(
          _contrast(palette.ink, secondary),
          greaterThanOrEqualTo(4.5),
          reason: '$kind',
        );
      }
    });
  }
}
