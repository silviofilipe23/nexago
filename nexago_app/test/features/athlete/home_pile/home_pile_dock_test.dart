import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/squad/domain/squad_models.dart';

import '../../squad/squad_test_support.dart';
import 'home_pile_shelf_test_support.dart';

Finder _shortcut(String name) => find.byKey(Key('home-shortcut-$name'));

void main() {
  setUpAll(setUpShelfTests);

  Future<void> pumpDock(
    WidgetTester tester, {
    int trainingBadge = 0,
    MySquad squad = MySquad.none,
    VoidCallback? onReserveTap,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    setShelfSurface(tester, size: size, textScale: textScale);
    await pumpShelf(
      tester,
      ShelfScenario(trainingBadge: trainingBadge, squad: squad),
      onReserveTap: onReserveTap,
    );
  }

  testWidgets('quatro atalhos na ordem, sem Squad nem selo', (tester) async {
    await pumpDock(tester);
    final lefts = [
      for (final name in ['reserve', 'ranking', 'trainings', 'my-tournaments'])
        tester.getTopLeft(_shortcut(name)).dx,
    ];
    expect(lefts, [...lefts]..sort());
    expect(_shortcut('squad'), findsNothing);
    expect(
      find.byKey(const Key('home-shortcut-trainings-badge')),
      findsNothing,
    );
  });

  testWidgets('Reservar chama a página', (tester) async {
    var taps = 0;
    await pumpDock(tester, onReserveTap: () => taps++);
    await tester.tap(_shortcut('reserve'));
    expect(taps, 1);
  });

  for (final (name, destination) in [
    ('ranking', 'athleteRanking'),
    ('trainings', 'athleteTrainings'),
    ('my-tournaments', 'myTournaments'),
  ]) {
    testWidgets('$name abre $destination', (tester) async {
      await pumpDock(tester);
      await tester.tap(_shortcut(name));
      await tester.pumpAndSettle();
      expect(find.text(destination), findsOneWidget);
    });
  }

  testWidgets('selo de Treinos: número até 9, depois 9+, e lido em voz alta', (
    tester,
  ) async {
    await pumpDock(tester, trainingBadge: 3);
    expect(find.text('3'), findsOneWidget);
    expect(find.bySemanticsLabel('Treinos, 3 novidades'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpDock(tester, trainingBadge: 12);
    expect(find.text('9+'), findsOneWidget);
  });

  testWidgets('embaixador: Squad sem selo, abre o Squad', (tester) async {
    await pumpDock(tester, squad: memberSquad());
    expect(find.byKey(const Key('home-shortcut-squad-badge')), findsNothing);
    await tester.tap(_shortcut('squad'));
    await tester.pumpAndSettle();
    expect(find.text('squad'), findsOneWidget);
  });

  testWidgets('convite em aberto: Squad com selo, abre o convite', (
    tester,
  ) async {
    await pumpDock(tester, squad: inviteSquad(id: 'inv-9'));
    expect(find.byKey(const Key('home-shortcut-squad-badge')), findsOneWidget);
    await tester.tap(_shortcut('squad'));
    await tester.pumpAndSettle();
    expect(find.text('squadInvite inv-9'), findsOneWidget);
  });

  testWidgets('cinco atalhos em 320 com fonte 1,3: cabe e o alvo passa de 44', (
    tester,
  ) async {
    await pumpDock(
      tester,
      squad: memberSquad(),
      size: const Size(320, 568),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    for (final name in ['reserve', 'ranking', 'trainings', 'squad']) {
      final size = tester.getSize(_shortcut(name));
      expect(size.shortestSide, greaterThanOrEqualTo(44));
    }
  });
}
