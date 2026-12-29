import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_shelf_data.dart';

import '../../squad/squad_test_support.dart';
import 'home_pile_shelf_test_support.dart';

/// Capturas da prateleira e da doca, para comparar a olho com o desenho:
/// `HOME_PILE_SHOTS=/pasta flutter test <este arquivo>`.
void main() {
  final skip = shelfShotsDir == null;
  setUpAll(setUpShelfTests);
  setUp(() => debugDisableShadows = false);

  const sizes = {
    '390': (size: Size(390, 844), text: 1.0),
    '320': (size: Size(320, 568), text: 1.0),
    '320x130': (size: Size(320, 568), text: 1.3),
    '390x130': (size: Size(390, 844), text: 1.3),
    'tablet': (size: Size(820, 1180), text: 1.0),
  };

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: label, value: screen) in sizes.entries) {
      testWidgets('${brightness.name} $label', (tester) async {
        setShelfSurface(tester, size: screen.size, textScale: screen.text);
        final controller = await pumpShelf(
          tester,
          ShelfScenario.full(),
          brightness: brightness,
        );
        final prefix = 'prateleira_${brightness.name}_$label';
        await saveShelfShot(tester, '${prefix}_recolhida');
        controller.open();
        await tester.pumpAndSettle();
        for (final tab in HomePileShelfTab.values) {
          await tester.tap(find.byKey(Key('home-shelf-tab-${tab.name}')));
          await tester.pumpAndSettle();
          await saveShelfShot(tester, '${prefix}_${tab.name}');
        }
        // "Pra você" é o grupo mais longo: o resto dele.
        await tester.tap(find.byKey(const Key('home-shelf-tab-forYou')));
        await tester.pumpAndSettle();
        for (var i = 1; i <= 2; i++) {
          await tester.drag(
            find.byKey(const Key('home-shelf-row')),
            Offset(-480.0 - 60 * i, 0),
          );
          await tester.pumpAndSettle();
          await saveShelfShot(tester, '${prefix}_forYou_$i');
        }
        debugDisableShadows = true;
      }, skip: skip);
    }

    testWidgets('${brightness.name} doca com Squad e inscrições', (
      tester,
    ) async {
      setShelfSurface(tester);
      await pumpShelf(
        tester,
        ShelfScenario(
          tournaments: [shelfTournament('a'), shelfTournament('b')],
          posts: [shelfPost('p')],
          trainingBadge: 12,
          squad: inviteSquad(),
        ),
        brightness: brightness,
      );
      await saveShelfShot(tester, 'doca_${brightness.name}_squad');
      debugDisableShadows = true;
    }, skip: skip);

    testWidgets('${brightness.name} só a doca', (tester) async {
      setShelfSurface(tester);
      await pumpShelf(tester, ShelfScenario(), brightness: brightness);
      await saveShelfShot(tester, 'doca_${brightness.name}_sozinha');
      debugDisableShadows = true;
    }, skip: skip);
  }
}
