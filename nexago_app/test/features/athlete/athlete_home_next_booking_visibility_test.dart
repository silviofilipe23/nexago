import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_taglines.dart';

import 'home_pile/athlete_home_page_test_support.dart';
import 'home_pile/home_pile_shelf_test_support.dart';
import 'home_pile/home_pile_sources_test_support.dart';
import 'home_pile/home_pile_test_support.dart';

const _bookingCard = ValueKey('home-pile-card-booking:b1');
const _focusCard = ValueKey('home-pile-card-focus:t1');

Finder _on(Key card, Finder matching) =>
    find.descendant(of: find.byKey(card), matching: matching);

Future<void> _pump(WidgetTester tester, PileSources sources) async {
  setShelfSurface(tester);
  await pumpHomePage(tester, sources: sources);
}

void main() {
  setUpAll(setUpShelfTests);

  testWidgets('topo sem frase do dia embaixo do nome', (tester) async {
    await _pump(tester, homeCommonDay());
    expect(find.textContaining('Oi, '), findsOneWidget);
    for (final phrase in athleteHomeTaglines.values.expand((p) => p)) {
      expect(find.text(phrase), findsNothing, reason: phrase);
    }
  });

  testWidgets('sem reserva: o card não aparece', (tester) async {
    await _pump(tester, PileSources(trainings: [pileTraining()]));
    expect(find.text('Treino'), findsOneWidget);
    expect(find.byKey(_bookingCard), findsNothing);
    expect(find.text('Sem próxima reserva agendada.'), findsNothing);
  });

  testWidgets('com reserva futura: o card grande aparece, sem pilha para '
      'abrir', (tester) async {
    await _pump(
      tester,
      PileSources(bookings: Stream.value([pileBooking(date: '2026-12-25')])),
    );
    expect(find.byKey(_bookingCard), findsOneWidget);
    expect(find.text('Arena Pé na Areia'), findsOneWidget);
    expect(find.textContaining('Quadra 2'), findsOneWidget);
    expect(find.text('Como chegar'), findsOneWidget);
    // Um card só: nada para abrir em leque nem para trazer para a frente.
    expect(find.byIcon(Icons.layers_outlined), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-pile-counter')));
    await pumpHomeMotion(tester);
    expect(find.text('Como chegar').hitTestable(), findsOneWidget);
  });

  testWidgets('dia do evento: o Focus é o 1º card e a reserva vem depois', (
    tester,
  ) async {
    final tournament = homeTournament();
    await _pump(
      tester,
      PileSources(
        clock: tournament.clock,
        focus: tournament.focus,
        cards: tournament.cards,
        eventRegistrations: tournament.eventRegistrations,
        bookings: Stream.value([pileBooking(date: '2026-12-26')]),
      ),
    );

    expect(find.text('Entrar no Modo Focus').hitTestable(), findsOneWidget);
    expect(_on(_focusCard, find.text('1 de 2')), findsOneWidget);
    // A reserva espera atrás, com a aba dizendo o que é.
    expect(_on(_bookingCard, find.text('Reserva')), findsOneWidget);
    expect(find.text('Como chegar').hitTestable(), findsNothing);
    expect(
      tester.getTopLeft(find.text('Reserva')).dy,
      lessThan(tester.getTopLeft(find.text('Modo Focus')).dy),
    );

    // Arrasta o Focus: "Depois". A reserva vem para a frente.
    await tester.drag(find.byKey(_focusCard), const Offset(300, 0));
    await pumpHomeMotion(tester);
    expect(find.text('Como chegar').hitTestable(), findsOneWidget);
    expect(find.text('Entrar no Modo Focus').hitTestable(), findsNothing);
  });

  testWidgets('fora do dia do evento: sem card do Focus', (tester) async {
    await _pump(tester, homeCommonDay());
    expect(find.byKey(_bookingCard), findsOneWidget);
    expect(find.byKey(_focusCard), findsNothing);
    expect(find.text('Entrar no Modo Focus'), findsNothing);
  });
}
