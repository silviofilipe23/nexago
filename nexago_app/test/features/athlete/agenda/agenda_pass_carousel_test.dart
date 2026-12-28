import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pass_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_card.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_carousel.dart';

import 'agenda_pass_card_test_support.dart';
import 'agenda_pass_test_support.dart';

final _deck = buildAgendaPassDeck(
  agendaPassFixtureItems(),
  now: agendaPassTestNow,
).items;

/// Baralho e barrinhas ligados como a página faz.
class _Host extends StatefulWidget {
  const _Host({
    super.key,
    required this.controller,
    required this.items,
    required this.opened,
  });

  final PageController controller;
  final List<AthleteAgendaItem> items;
  final List<String> opened;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late int _page = widget.controller.initialPage;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Expanded(
          child: AgendaPassCarousel(
            controller: widget.controller,
            items: widget.items,
            now: agendaPassTestNow,
            onPageChanged: (page) => setState(() => _page = page),
            onOpen: (item) => widget.opened.add(item.id),
          ),
        ),
        AgendaPassIndicators(
          count: widget.items.length,
          current: _page,
          activeColor: Colors.blue,
          onSelect: (page) => widget.controller.animateToPage(
            page,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          ),
        ),
        const SizedBox(height: 200),
      ],
    ),
  );
}

void main() {
  setUpAll(setUpAgendaPassTests);

  Future<(PageController, List<String>)> pumpDeck(
    WidgetTester tester, {
    int initialPage = 1,
    List<AthleteAgendaItem>? items,
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) async {
    setAgendaPassSurface(tester, size: size, textScale: textScale);
    final controller = PageController(initialPage: initialPage);
    addTearDown(controller.dispose);
    final opened = <String>[];
    await pumpAgendaPassHost(
      tester,
      _Host(
        key: UniqueKey(),
        controller: controller,
        items: items ?? _deck,
        opened: opened,
      ),
      brightness: brightness,
      overrides: agendaPassOverrides(),
    );
    await tester.pump();
    return (controller, opened);
  }

  Rect cardRect(WidgetTester tester, String id) => tester.getRect(
    find.byWidgetPredicate((w) => w is AgendaPassCard && w.item.id == id),
  );

  testWidgets('os dois seguintes espiam na borda direita, um atrás do outro', (
    tester,
  ) async {
    await pumpDeck(tester);
    final front = cardRect(tester, 'reserva-12');
    final second = cardRect(tester, 'clubinho-13');
    final third = cardRect(tester, 'aula-14');
    expect(front.left, 16);
    expect(second.right, greaterThan(front.right));
    expect(third.right, greaterThan(second.right));
    expect(third.right, moreOrLessEquals(390 - 16));
    expect(second.height, lessThan(front.height));
    // O que já passou não ocupa a tela.
    expect(
      find.byWidgetPredicate(
        (w) => w is AgendaPassCard && w.item.id == 'aula-12',
      ),
      findsNothing,
    );
  });

  testWidgets('toque abre o da frente', (tester) async {
    final (_, opened) = await pumpDeck(tester);
    await tester.tapAt(cardRect(tester, 'reserva-12').center);
    expect(opened, ['reserva-12']);
  });

  testWidgets('toque na borda dos de trás não abre nada', (tester) async {
    final (_, opened) = await pumpDeck(tester);
    final third = cardRect(tester, 'aula-14');
    await tester.tapAt(Offset(third.right - 3, third.center.dy));
    expect(opened, isEmpty);
  });

  testWidgets('arrastar para o lado troca o passe, e o novo recebe o toque', (
    tester,
  ) async {
    final (controller, opened) = await pumpDeck(tester);
    await tester.drag(find.byType(PageView), const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(controller.page, 2);
    expect(cardRect(tester, 'clubinho-13').left, 16);
    await tester.tapAt(cardRect(tester, 'clubinho-13').center);
    expect(opened, ['clubinho-13']);
  });

  testWidgets('no meio do arrasto o próximo já está subindo', (tester) async {
    await pumpDeck(tester);
    final before = cardRect(tester, 'clubinho-13');
    final gesture = await tester.startGesture(const Offset(300, 300));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-170, 0));
    await tester.pump();
    expect(cardRect(tester, 'reserva-12').left, lessThan(-100));
    expect(cardRect(tester, 'clubinho-13').height, greaterThan(before.height));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('leitor de tela só encontra o passe da frente', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDeck(tester);
    expect(find.bySemanticsLabel(RegExp('^Abrir detalhe')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^Abrir detalhe: Reserva')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('um compromisso só: o passe ocupa a largura toda', (
    tester,
  ) async {
    await pumpDeck(tester, initialPage: 0, items: [_deck[1]]);
    final card = cardRect(tester, 'reserva-12');
    expect(card.left, 16);
    expect(card.right, 390 - 16);
  });

  testWidgets('barrinha leva ao passe dela, tem 44 de altura e a atual é '
      'mais larga', (tester) async {
    final (controller, _) = await pumpDeck(tester);
    Finder bar(int i) => find.byKey(ValueKey('agenda-pass-indicator-$i'));
    expect(tester.getSize(bar(1)).height, 44);
    expect(
      tester.getSize(bar(1)).width,
      greaterThan(tester.getSize(bar(0)).width * 1.5),
    );
    await tester.tap(bar(4));
    await tester.pumpAndSettle();
    expect(controller.page, 4);
    expect(
      tester.getSize(bar(4)).width,
      greaterThan(tester.getSize(bar(1)).width * 1.5),
    );
  });

  testWidgets('barrinhas falam com o leitor de tela', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDeck(tester);
    final current = find.bySemanticsLabel('Compromisso 2 de 7');
    expect(
      tester.getSemantics(current),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('baralho grande mostra uma janela de barrinhas', (tester) async {
    setAgendaPassSurface(tester);
    await pumpAgendaPassHost(
      tester,
      Center(
        child: AgendaPassIndicators(
          count: 30,
          current: 29,
          activeColor: Colors.blue,
          onSelect: (_) {},
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey('agenda-pass-indicator-29')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('agenda-pass-indicator-0')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nada estoura em nenhum passe, tamanho, fonte e tema', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      for (final (size, textScale) in [
        (const Size(390, 844), 1.0),
        (const Size(390, 844), 1.3),
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 1.3),
      ]) {
        for (var page = 0; page < _deck.length; page++) {
          await pumpDeck(
            tester,
            initialPage: page,
            size: size,
            textScale: textScale,
            brightness: brightness,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'passe $page, $size, x$textScale, $brightness',
          );
        }
      }
    }
  });
}
