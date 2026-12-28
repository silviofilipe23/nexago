import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'athlete_home_page_test_support.dart';
import 'home_pile_body_test_support.dart';
import 'home_pile_shelf_test_support.dart' hide setUpShelfTests;
import 'home_pile_shelf_test_support.dart' as shelf show setUpShelfTests;
import 'home_pile_sources_test_support.dart';
import 'home_pile_test_support.dart';

/// Só gera imagem da Início inteira, para comparar a olho com o desenho:
/// `HOME_PILE_SHOTS=/pasta flutter test --no-pub <este arquivo>`.
void main() {
  setUpAll(shelf.setUpShelfTests);

  Future<void> settle(WidgetTester tester) => pumpHomeMotion(tester);

  Future<void> openShelf(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('home-shelf-peek')));
    await settle(tester);
  }

  Future<void> openFan(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('home-pile-counter')).last);
    await settle(tester);
  }

  final scenes = <String, _Scene>{
    'comum': _Scene(homeCommonDay, notifications: 3, messages: 1),
    'torneio': _Scene(homeTournament, notifications: 1),
    'torneio-chamou': _Scene(() => homeTournament(called: true)),
    'conta-nova': _Scene(
      homeNewAccount,
      xp: 0,
      // Quem acabou de chegar não segue jogo nenhum.
      shelf: () => ShelfScenario(tournaments: [shelfTournament('open')]),
    ),
    'tudo-em-dia': _Scene(homeAllClear),
    'tudo-em-dia-linhas': _Scene(
      () => PileSources(
        bookings: Stream.value([pileBooking()]),
        trainings: [pileTraining(rsvp: 'going')],
      ),
      then: (tester) async {
        for (var i = 0; i < 2; i++) {
          await tester.dragFrom(const Offset(160, 260), const Offset(200, 0));
          await settle(tester);
        }
        await tester.tap(find.text('Início'));
        await settle(tester);
      },
    ),
    'prateleira': _Scene(homeCommonDay, then: openShelf),
    'leque': _Scene(homeCommonDay, then: openFan),
    'cobranca': _Scene(() => PileSources(charges: [pileCharge()])),
    'treino': _Scene(() => PileSources(trainings: [pileTraining()])),
    'convite': _Scene(() => PileSources(partnerInvites: [pilePartnerInvite()])),
    'erro': _Scene(homeUnavailable),
    'carregando': _Scene(homeLoading),
  };

  const screens = [
    ('390', Size(390, 844), Brightness.dark, 1.0),
    ('390-claro', Size(390, 844), Brightness.light, 1.0),
    ('390-letra130', Size(390, 844), Brightness.dark, 1.3),
    ('320', Size(320, 568), Brightness.dark, 1.0),
    ('tablet', Size(820, 1180), Brightness.dark, 1.0),
    ('deitado', Size(844, 390), Brightness.dark, 1.0),
  ];

  for (final (screen, size, brightness, textScale) in screens) {
    for (final MapEntry(key: name, value: scene) in scenes.entries) {
      testWidgets('$name-$screen', skip: homePileShotsDir == null, (
        tester,
      ) async {
        // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
        debugDisableShadows = false;
        setShelfSurface(tester, size: size, textScale: textScale);
        if (size.height < 700) {
          // Aparelho baixo não tem entalhe nem barra de gestos.
          const insets = FakeViewPadding(top: 20);
          tester.view.padding = insets;
          tester.view.viewPadding = insets;
        }
        await pumpHomePage(
          tester,
          sources: scene.sources(),
          shelf: scene.shelf(),
          brightness: brightness,
          notifications: scene.notifications,
          messages: scene.messages,
          xp: scene.xp,
        );
        await loadPileImages(tester);
        await settle(tester);
        await scene.then?.call(tester);
        await loadPileImages(tester);
        await savePileShot(tester, '$name-$screen');
        debugDisableShadows = true;
      });
    }
  }
}

class _Scene {
  const _Scene(
    this.sources, {
    this.notifications = 0,
    this.messages = 0,
    this.xp = 30,
    this.shelf = ShelfScenario.full,
    this.then,
  });

  final PileSources Function() sources;
  final int notifications;
  final int messages;
  final int xp;
  final ShelfScenario Function() shelf;
  final Future<void> Function(WidgetTester tester)? then;
}
