import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pass_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_blank_pass.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_carousel.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_palette.dart';

import 'agenda_pass_card_test_support.dart';
import 'agenda_pass_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `AGENDA_PASS_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final skip = agendaPassShotsDir == null;

  setUpAll(setUpAgendaPassTests);

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget child, {
    required Brightness brightness,
    required Size size,
    required double textScale,
    int freeArenas = 0,
    DateTime? nextMatchAt,
    double drag = 0,
  }) async {
    // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
    debugDisableShadows = false;
    setAgendaPassSurface(tester, size: size, textScale: textScale);
    await pumpAgendaPassHost(
      tester,
      child,
      brightness: brightness,
      overrides: agendaPassOverrides(
        forecast: agendaPassDryForecast,
        freeArenas: freeArenas,
        nextMatch: nextMatchAt == null
            ? null
            : agendaPassNextMatch(at: nextMatchAt),
      ),
    );
    await tester.pump();
    if (drag != 0) {
      final gesture = await tester.startGesture(size.center(Offset.zero));
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(Offset(drag, 0));
      await tester.pump();
    }
    await saveAgendaPassShot(tester, name);
    debugDisableShadows = true;
  }

  void deckShot(
    String name, {
    required int index,
    DateTime? now,
    List<AthleteAgendaItem>? items,
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    double top = 185,
    double bottom = 293,
    DateTime? nextMatchAt,
    double drag = 0,
  }) {
    testWidgets(name, skip: skip, (tester) async {
      final clock = now ?? agendaPassTestNow;
      final deck =
          items ??
          buildAgendaPassDeck(agendaPassFixtureItems(), now: clock).items;
      final controller = PageController(initialPage: index);
      addTearDown(controller.dispose);
      await shoot(
        tester,
        name,
        Column(
          children: [
            SizedBox(height: top),
            Expanded(
              child: AgendaPassCarousel(
                controller: controller,
                items: deck,
                now: clock,
                onPageChanged: (_) {},
                onOpen: (_) {},
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AgendaPassIndicators(
                count: deck.length,
                current: index,
                activeColor: agendaPassKindColor(deck[index].kind),
                onSelect: (_) {},
              ),
            ),
            SizedBox(height: bottom - 44),
          ],
        ),
        brightness: brightness,
        size: size,
        textScale: textScale,
        nextMatchAt: nextMatchAt,
        drag: drag,
      );
    });
  }

  void blankShot(
    String name, {
    Brightness brightness = Brightness.dark,
    int freeArenas = 0,
    Size size = const Size(390, 844),
    double textScale = 1,
    double top = 110,
    double bottom = 198,
    double drag = 0,
  }) {
    testWidgets(name, skip: skip, (tester) async {
      await shoot(
        tester,
        name,
        Padding(
          padding: EdgeInsets.only(top: top, bottom: bottom),
          child: AgendaBlankPassCarousel(onAction: (_) {}),
        ),
        brightness: brightness,
        size: size,
        textScale: textScale,
        freeArenas: freeArenas,
        drag: drag,
      );
    });
  }

  final eventDay = DateTime(2027, 1, 16, 9, 25);
  final liveDeck = [
    agendaPassTournament(
      'open-verao',
      DateTime(2027, 1, 16),
      DateTime(2027, 1, 17),
      isLive: true,
    ),
    agendaPassRental('reserva-19', DateTime(2027, 1, 19, 19), now: eventDay),
  ];

  deckShot('01-reserva-hoje', index: 1);
  deckShot('02-aula-feita', index: 0);
  deckShot('03-clubinho-pix', index: 2);
  deckShot('04-bora-jogar', index: 4);
  deckShot('05-torneio-antes', index: 5);
  deckShot(
    '06-torneio-ao-vivo',
    index: 0,
    now: eventDay,
    items: liveDeck,
    // 09:40 em Brasília.
    nextMatchAt: DateTime.utc(2027, 1, 16, 12, 40),
  );
  deckShot('07-reserva-7-dias', index: 6);
  deckShot('08-arrasto', index: 1, drag: -170);
  deckShot('09-claro-reserva', index: 1, brightness: Brightness.light);
  deckShot('10-claro-aula-feita', index: 0, brightness: Brightness.light);
  deckShot('11-claro-clubinho', index: 2, brightness: Brightness.light);
  deckShot(
    '12-pequeno-320x568',
    index: 1,
    size: const Size(320, 568),
    top: 120,
    bottom: 170,
  );
  deckShot('13-fonte-1-3', index: 1, textScale: 1.3);
  deckShot('14-fonte-1-3-aula', index: 3, textScale: 1.3);
  blankShot('15-branco-escuro', freeArenas: 3);
  blankShot('16-branco-escuro-sem-numero');
  blankShot('17-branco-claro', brightness: Brightness.light, freeArenas: 3);
  blankShot('18-branco-arrasto', freeArenas: 3, drag: -170);
  blankShot(
    '19-branco-320-fonte-1-3',
    size: const Size(320, 568),
    textScale: 1.3,
    top: 80,
    bottom: 100,
  );
}
