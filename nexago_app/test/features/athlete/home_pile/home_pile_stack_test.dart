import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_stack.dart';

import 'home_pile_stack_test_support.dart';
import 'home_pile_test_support.dart';

const _booking = 'booking:b1';
const _charge = 'pending:charge';
const _registration = 'registration:r1';
final _training = pileTrainingCard().id;

/// Pendência na frente: o arrasto é "Depois".
List<HomePileCard> _pendingFirst() {
  final six = pileSixCards();
  return [six[2], six[3], six[0], six[5]];
}

const _frame = Duration(milliseconds: 16);

/// Arrasta devagar e solta parado: só a distância conta.
Future<TestGesture> _dragSlowly(
  WidgetTester tester,
  String id,
  Offset by,
) async {
  final gesture = await tester.startGesture(pileRectOf(tester, id).center);
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(by / 10);
    await tester.pump(_frame);
  }
  await tester.pump(const Duration(milliseconds: 200));
  return gesture;
}

/// Pela posição: no leque o cartão inteiro da frente é o alvo do toque.
Future<void> _tapCounter(WidgetTester tester) =>
    tester.tapAt(tester.getCenter(find.textContaining(RegExp(r'^1 de \d+$'))));

double _opacityOf(WidgetTester tester, String id) => tester
    .widgetList<Opacity>(
      find.descendant(of: pileCardFinder(id), matching: find.byType(Opacity)),
    )
    .first
    .opacity;

/// O id do cartão pintado por cima dos outros.
String _topmost(WidgetTester tester) {
  final stack = tester.widget<Stack>(
    find
        .ancestor(
          of: find.byWidgetPredicate(
            (w) => w is Positioned && '${w.key}'.contains('home-pile-card-'),
          ),
          matching: find.byType(Stack),
        )
        .first,
  );
  final key = stack.children.last.key! as ValueKey<String>;
  return key.value.replaceFirst('home-pile-card-', '');
}

void main() {
  setUpAll(setUpHomePileStackTests);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  group('arrasto', () {
    testWidgets('segue o dedo e gira de leve', (tester) async {
      setHomePileSurface(tester);
      await pumpPile(tester, cards: _pendingFirst());
      final before = pileRectOf(tester, _charge);

      final gesture = await tester.startGesture(before.center);
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();

      expect(
        pileRectOf(tester, _charge).center.dx - before.center.dx,
        greaterThan(50),
      );
      final transform = tester.widget<Transform>(
        find
            .descendant(
              of: pileCardFinder(_charge),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(transform.transform.entry(1, 0), greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('passou da distância: "Depois" manda para o fim', (
      tester,
    ) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst());

      final gesture = await _dragSlowly(tester, _charge, const Offset(160, 0));
      expect(find.text('Depois'), findsOneWidget);
      await gesture.up();
      await tester.pump();
      expect(host.log, ['defer $_charge']);
      expect(_topmost(tester), _charge, reason: 'sai por cima, não some');

      await tester.pumpAndSettle();
      expect(_topmost(tester), 'pending:invite');
      expect(find.text('Depois'), findsNothing);
    });

    testWidgets('compromisso: o mesmo gesto é "Já vi" e o cartão sai', (
      tester,
    ) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: pileSixCards());

      final gesture = await _dragSlowly(
        tester,
        _booking,
        const Offset(-160, 0),
      );
      expect(find.text('Já vi'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(host.log, ['ack $_booking']);
      expect(pileCardFinder(_booking), findsNothing);
      expect(find.text('1 de 5'), findsOneWidget);
    });

    testWidgets('não passou da distância: volta para o lugar', (tester) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst());
      final before = pileRectOf(tester, _charge);

      final gesture = await _dragSlowly(tester, _charge, const Offset(80, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(host.log, isEmpty);
      expect(pileRectOf(tester, _charge), rectMoreOrLessEquals(before));
    });

    testWidgets('peteleco curto vale pela velocidade', (tester) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst());
      await tester.fling(
        find.text('Ação Cobrança vencida'),
        const Offset(70, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(host.log, ['defer $_charge']);
    });

    testWidgets('peteleco de volta desiste', (tester) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst());
      final gesture = await _dragSlowly(tester, _charge, const Offset(180, 0));
      for (var i = 1; i <= 4; i++) {
        await gesture.moveBy(
          const Offset(-14, 0),
          timeStamp: Duration(seconds: 1, milliseconds: 8 * i),
        );
      }
      await gesture.up(timeStamp: const Duration(seconds: 1, milliseconds: 33));
      await tester.pumpAndSettle();
      expect(host.log, isEmpty);
    });

    testWidgets('os de trás sobem conforme o da frente sai', (tester) async {
      setHomePileSurface(tester);
      await pumpPile(tester, cards: _pendingFirst());
      final before = pileRectOf(tester, 'pending:invite');

      final gesture = await _dragSlowly(tester, _charge, const Offset(140, 0));
      final during = pileRectOf(tester, 'pending:invite');
      expect(during.width, greaterThan(before.width));
      expect(during.top, greaterThan(before.top));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('sem onDefer resiste e volta', (tester) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: [_pendingFirst().first]);
      final before = pileRectOf(tester, _charge);

      final gesture = await _dragSlowly(tester, _charge, const Offset(300, 0));
      final moved = pileRectOf(tester, _charge).center.dx - before.center.dx;
      expect(moved, inInclusiveRange(20, 90));
      expect(find.text('Depois'), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(host.log, isEmpty);
      expect(pileRectOf(tester, _charge), rectMoreOrLessEquals(before));
    });

    testWidgets('compromisso sozinho ainda aceita "Já vi"', (tester) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: [pileBookingCard()]);
      final gesture = await _dragSlowly(tester, _booking, const Offset(160, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(host.log, ['ack $_booking']);
    });

    testWidgets('a página que ignora o pedido recebe o cartão de volta', (
      tester,
    ) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst(), obeys: false);
      final before = pileRectOf(tester, _charge);
      final gesture = await _dragSlowly(tester, _charge, const Offset(160, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(host.log, ['defer $_charge']);
      expect(_topmost(tester), _charge);
      expect(pileRectOf(tester, _charge), rectMoreOrLessEquals(before));
    });

    testWidgets('dois arrastos seguidos, sem esperar o primeiro acabar', (
      tester,
    ) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst());
      for (final id in [_charge, 'pending:invite']) {
        final gesture = await _dragSlowly(tester, id, const Offset(130, 0));
        await gesture.up();
        await tester.pump(_frame);
        await tester.pump(_frame);
      }
      expect(host.log, ['defer $_charge', 'defer pending:invite']);
      await tester.pumpAndSettle();
      expect(_topmost(tester), _booking);
    });

    testWidgets('não toca no botão do cartão nem disputa a rolagem vertical', (
      tester,
    ) async {
      setHomePileSurface(tester);
      var pressed = 0;
      var pulled = 0.0;
      final host = PileHost(
        cards: _pendingFirst(),
        bodyBuilder: (_, card) =>
            PileFakeBody(card: card, onPressed: () => pressed++),
      );
      await pumpPileArea(
        tester,
        GestureDetector(
          onVerticalDragUpdate: (d) => pulled += d.delta.dy,
          child: host,
        ),
      );
      final button = find.text('Ação Cobrança vencida');
      await tester.drag(button, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(pulled, lessThan(-60));

      await tester.drag(button, const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(pressed, 0);

      await tester.tap(button);
      expect(pressed, 1);
      await tester.pumpAndSettle();
    });
  });

  group('abas e leque', () {
    testWidgets('tocar na aba traz o cartão para a frente', (tester) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: pileSixCards());
      await tester.tapAt(
        pileRectOf(tester, _training).topCenter + const Offset(0, 14),
      );
      await tester.pumpAndSettle();
      expect(host.log, ['front $_training']);
      expect(_topmost(tester), _training);
      expect(find.text('Ação Treino'), findsOneWidget);
    });

    testWidgets('"1 de N" abre o leque e fecha de volta', (tester) async {
      setHomePileSurface(tester);
      final controller = HomePileStackController();
      addTearDown(controller.dispose);
      await pumpPile(tester, cards: pileSixCards(), controller: controller);
      expect(_opacityOf(tester, _registration), 0);

      await _tapCounter(tester);
      await tester.pumpAndSettle();
      expect(controller.isFanned.value, isTrue);
      expect(_opacityOf(tester, _registration), 1);
      final tops = [
        for (final card in pileSixCards()) pileRectOf(tester, card.id).top,
      ];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i - 1] - tops[i], moreOrLessEquals(48, epsilon: 0.5));
      }

      await _tapCounter(tester);
      await tester.pumpAndSettle();
      expect(controller.isFanned.value, isFalse);
      expect(_opacityOf(tester, _registration), 0);
    });

    testWidgets('no leque, tocar no último traz e fecha', (tester) async {
      setHomePileSurface(tester);
      final controller = HomePileStackController();
      addTearDown(controller.dispose);
      final host = await pumpPile(
        tester,
        cards: pileSixCards(),
        controller: controller,
      );
      await _tapCounter(tester);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.text('Inscrição')));
      await tester.pumpAndSettle();
      expect(host.log, ['front $_registration']);
      expect(controller.isFanned.value, isFalse);
      expect(_topmost(tester), _registration);
    });

    testWidgets('a página fecha o leque pelo controlador', (tester) async {
      setHomePileSurface(tester);
      final controller = HomePileStackController();
      addTearDown(controller.dispose);
      await pumpPile(tester, cards: pileSixCards(), controller: controller);
      await _tapCounter(tester);
      await tester.pumpAndSettle();
      controller.collapse();
      await tester.pumpAndSettle();
      expect(controller.isFanned.value, isFalse);
    });

    testWidgets('a pilha que fica com um cartão fecha o leque', (tester) async {
      setHomePileSurface(tester);
      final controller = HomePileStackController();
      addTearDown(controller.dispose);
      final cards = pileSixCards().take(2).toList();
      final host = await pumpPile(tester, cards: cards, controller: controller);
      await _tapCounter(tester);
      await tester.pumpAndSettle();
      host.remove(_training);
      await tester.pumpAndSettle();
      expect(controller.isFanned.value, isFalse);
      await _tapCounter(tester);
      await tester.pumpAndSettle();
      expect(controller.isFanned.value, isFalse);
    });

    testWidgets('em tela baixa o leque rola até a última aba', (tester) async {
      setHomePileSurface(tester, size: const Size(320, 568));
      final host = await pumpPile(tester, cards: pileSixCards());
      await _tapCounter(tester);
      await tester.pumpAndSettle();
      final hidden = pileRectOf(tester, _registration).top;

      await tester.dragFrom(
        tester.getCenter(find.text('Treino')),
        const Offset(0, 200),
      );
      await tester.pumpAndSettle();
      expect(pileRectOf(tester, _registration).top, greaterThan(hidden));
      await tester.tapAt(tester.getCenter(find.text('Inscrição')));
      await tester.pumpAndSettle();
      expect(host.log, ['front $_registration']);
    });
  });

  group('lista que muda', () {
    testWidgets('o resolvido sobe e sai, o próximo assume', (tester) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst());
      final before = pileRectOf(tester, _charge);

      host.remove(_charge);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final during = pileRectOf(tester, _charge);
      expect(during.top, lessThan(before.top));
      expect(_topmost(tester), _charge);

      await tester.pumpAndSettle();
      expect(pileCardFinder(_charge), findsNothing);
      expect(
        pileRectOf(tester, 'pending:invite'),
        rectMoreOrLessEquals(before),
      );
    });

    testWidgets('o que volta desce de onde estava, sem salto', (tester) async {
      setHomePileSurface(tester);
      final cards = _pendingFirst();
      final host = await pumpPile(tester, cards: cards);
      host.remove(_charge);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final leaving = pileRectOf(tester, _charge).top;

      host.replace(cards);
      await tester.pump();
      expect(
        pileRectOf(tester, _charge).top,
        moreOrLessEquals(leaving, epsilon: 1),
      );
      await tester.pumpAndSettle();
      expect(_topmost(tester), _charge);
    });

    testWidgets('nenhum cartão salta quando a lista muda no meio do voo', (
      tester,
    ) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: pileSixCards());
      final gesture = await _dragSlowly(tester, _booking, const Offset(120, 0));
      await gesture.up();
      await tester.pump();

      Map<String, Offset> positions() => {
        for (final card in pileSixCards())
          if (pileCardFinder(card.id).evaluate().isNotEmpty &&
              _opacityOf(tester, card.id) > 0.05)
            card.id: pileRectOf(tester, card.id).center,
      };
      for (var step = 0; step < 60; step++) {
        final before = positions();
        if (step == 4) host.remove(_charge);
        if (step == 9) host.replace(host.cards.reversed.toList());
        if (step == 16) host.replace([pileBookingCard(), ...host.cards]);
        // O quadro da mudança não anda no tempo: ninguém pode sair do lugar.
        await tester.pump();
        final after = positions();
        for (final MapEntry(:key, :value) in before.entries) {
          if (after[key] case final now?) {
            expect((now - value).distance, lessThan(1), reason: '$step $key');
          }
        }
        await tester.pump(_frame);
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('o cartão da mão que some da lista larga o dedo', (
      tester,
    ) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst());
      final gesture = await _dragSlowly(tester, _charge, const Offset(130, 0));
      host.remove(_charge);
      await tester.pump(_frame);
      await gesture.moveBy(const Offset(20, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(host.log, isEmpty);
      expect(pileCardFinder(_charge), findsNothing);
    });
  });

  group('reduzir movimento', () {
    testWidgets('arrasto, leque e saída vão direto ao fim', (tester) async {
      setHomePileSurface(tester);
      final host = await pumpPile(tester, cards: _pendingFirst(), still: true);
      final front = pileRectOf(tester, _charge);

      final gesture = await _dragSlowly(tester, _charge, const Offset(160, 0));
      await gesture.up();
      await tester.pump();
      expect(host.log, ['defer $_charge']);
      expect(pileRectOf(tester, 'pending:invite'), rectMoreOrLessEquals(front));

      host.remove('pending:invite');
      await tester.pump();
      expect(pileCardFinder('pending:invite'), findsNothing);
      expect(pileRectOf(tester, _booking), rectMoreOrLessEquals(front));

      await _tapCounter(tester);
      await tester.pump();
      expect(_opacityOf(tester, _charge), 1);
      final fanned = pileRectOf(tester, _charge);
      await tester.pump(const Duration(milliseconds: 400));
      expect(pileRectOf(tester, _charge), fanned);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('leitor de tela', () {
    testWidgets('aba é botão, frente tem a ação do arrasto', (tester) async {
      setHomePileSurface(tester);
      final handle = tester.ensureSemantics();
      final host = await pumpPile(tester, cards: pileSixCards());
      expect(
        find.bySemanticsLabel('Ver a pilha inteira. 1 de 6'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Treino, amanhã, 07:00')),
        isSemantics(
          isButton: true,
          hasTapAction: true,
          hint: 'Trazer para a frente',
        ),
      );
      tester.semantics.customAction(
        find.semantics.byPredicate(
          (node) =>
              node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
              false,
        ),
        const CustomSemanticsAction(label: 'Já vi'),
      );
      await tester.pumpAndSettle();
      expect(host.log, ['ack $_booking']);
      handle.dispose();
    });
  });

  for (final brightness in Brightness.values) {
    testWidgets('320×568 com letra 1,3× não estoura (${brightness.name})', (
      tester,
    ) async {
      setHomePileSurface(tester, size: const Size(320, 568), textScale: 1.3);
      final host = await pumpPile(
        tester,
        cards: pileSixCards(),
        brightness: brightness,
      );
      await _tapCounter(tester);
      await tester.pumpAndSettle();
      await _tapCounter(tester);
      await tester.pumpAndSettle();
      for (final card in pileSixCards()) {
        host.remove(card.id);
        await tester.pump(const Duration(milliseconds: 90));
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
