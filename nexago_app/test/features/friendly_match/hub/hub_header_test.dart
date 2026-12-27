import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

import '../../tournaments/category_scoreboard/sheet_test_support.dart';
import 'hub_scenario.dart';
import 'hub_test_support.dart';

const _received = InviteHubGroup.received;
const _sent = InviteHubGroup.sent;
const _games = InviteHubGroup.games;
const _history = InviteHubGroup.history;

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await loadScoreboardFonts();
  });

  testWidgets('voltar sai da tela', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    await hub.tap(find.byKey(const Key('hub-back')));

    expect(find.text('tela anterior'), findsOneWidget);
  });

  testWidgets('aberta direto pelo push, voltar leva ao início', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(onlyPage: true);

    await hub.tap(find.byKey(const Key('hub-back')));

    expect(hub.visits, ['/']);
  });

  testWidgets('as abas contam os itens; Histórico não tem selo', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    String? badge(InviteHubGroup group) => tester
        .widgetList<Text>(
          find.descendant(of: hub.tab(group), matching: find.byType(Text)),
        )
        .map((text) => text.data)
        .where((text) => text != group.label)
        .firstOrNull;

    expect(badge(_received), '2');
    expect(badge(_sent), '2');
    expect(badge(_games), '2');
    expect(badge(_history), isNull);
  });

  testWidgets('grupo vazio não mostra selo', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(groups: emptyGroups);

    expect(find.text('0'), findsNothing);
    expect(hub.next, findsNothing);
  });

  testWidgets('"esperam você" conta a fila e fala no singular com um só', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();
    Finder text(String value) =>
        find.descendant(of: hub.next, matching: find.text(value));

    expect(text('5'), findsOneWidget);
    expect(text('esperam você'), findsOneWidget);

    hub.emit(emptyGroups.copyWith(received: [caioInvite]));
    await hub.settle();
    expect(text('1'), findsOneWidget);
    expect(text('espera você'), findsOneWidget);

    hub.emit(emptyGroups);
    await hub.settle();
    expect(hub.next, findsNothing);
  });

  testWidgets(
      'ao rolar, o título vai para o lado do voltar e o controle '
      'sobe', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();
    final back = tester.getRect(find.byKey(const Key('hub-back')));
    final tabsBefore = tester.getTopLeft(hub.tab(_received)).dy;
    final titleBefore = tester.getRect(hub.title);

    await hub.scrollBy(200);

    final title = tester.getRect(hub.title);
    expect(titleBefore.top, greaterThan(back.bottom));
    expect(title.height, moreOrLessEquals(titleBefore.height / 2));
    expect(title.left, greaterThan(back.right));
    expect(title.center.dy, moreOrLessEquals(back.center.dy, epsilon: 1));
    expect(tester.getTopLeft(hub.tab(_received)).dy, tabsBefore - 53);
  });

  testWidgets('o cabeçalho segue a rolagem do grupo que entra', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();
    final expanded = tester.getTopLeft(hub.tab(_received)).dy;

    await hub.scrollBy(200);
    final gesture = await tester.startGesture(const Offset(340, 600));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-195, 0));
    await tester.pump();

    final page = tester.getTopLeft(hub.page(_sent)).dx / 390;
    expect(page, inExclusiveRange(0.3, 0.7));
    expect(
      tester.getTopLeft(hub.tab(_received)).dy,
      moreOrLessEquals(expanded - 53 * page, epsilon: 0.6),
    );
    await gesture.up();
    await hub.settle();
  });

  testWidgets('o indicador acompanha o dedo entre os grupos', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();
    final from = tester.getRect(hub.tab(_received));
    final to = tester.getRect(hub.tab(_sent));
    expect(tester.getRect(hub.indicator).left, moreOrLessEquals(from.left));
    expect(tester.getRect(hub.indicator).width, moreOrLessEquals(from.width));

    final gesture = await tester.startGesture(const Offset(340, 600));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-150, 0));
    await tester.pump();

    final f = 1 - tester.getTopLeft(hub.page(_sent)).dx / 390;
    final indicator = tester.getRect(hub.indicator);
    expect(f, inExclusiveRange(0.2, 0.6));
    expect(
      indicator.left,
      moreOrLessEquals(from.left + (to.left - from.left) * f, epsilon: 0.5),
    );
    expect(
      indicator.width,
      moreOrLessEquals(from.width + (to.width - from.width) * f, epsilon: 0.5),
    );
    await gesture.up();
    await hub.settle();
  });

  testWidgets('voltar, pílula e abas têm alvo de toque de 44', (tester) async {
    useScreen(tester, width: 320);
    final hub = HubHarness(tester);
    await hub.open();

    for (final finder in [
      find.byKey(const Key('hub-back')),
      hub.next,
      for (final group in InviteHubGroup.values) hub.tab(group),
    ]) {
      final size = tester.getSize(finder);
      expect(size.height, greaterThanOrEqualTo(44));
      expect(size.width, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('em 320 com fonte grande, o título não encosta na pílula', (
    tester,
  ) async {
    useScreen(tester, width: 320, height: 700, textScale: 1.3);
    final hub = HubHarness(tester);
    await hub.open();
    Rect title() => tester.getRect(hub.title);
    Rect pill() => tester.getRect(hub.next);
    expect(title().overlaps(pill()), isFalse);

    await hub.scrollBy(200);

    expect(title().right, lessThanOrEqualTo(pill().left));
    expect(pill().height, 44);
  });

  testWidgets('quando as abas não cabem, a selecionada fica à vista', (
    tester,
  ) async {
    useScreen(tester, width: 320, height: 700, textScale: 1.3);
    final hub = HubHarness(tester);
    await hub.open();

    for (final group in [_games, _history, _received]) {
      await tester.ensureVisible(hub.tab(group));
      await hub.tap(hub.tab(group));
      final rect = tester.getRect(hub.tab(group));
      expect(rect.left, greaterThanOrEqualTo(14), reason: group.name);
      expect(rect.right, lessThanOrEqualTo(306), reason: group.name);
    }
  });

  testWidgets('leitura de tela: abas com papel, contagem e seleção', (
    tester,
  ) async {
    useScreen(tester);
    final semantics = tester.ensureSemantics();
    final hub = HubHarness(tester);
    await hub.open();

    expect(
      tester.getSemantics(hub.tab(_received)),
      isSemantics(
        label: 'Recebidos, 2',
        role: SemanticsRole.tab,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(hub.tab(_history)),
      isSemantics(
        label: 'Histórico',
        role: SemanticsRole.tab,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('leitura de tela: a pílula diz quantos e para onde leva', (
    tester,
  ) async {
    useScreen(tester);
    final semantics = tester.ensureSemantics();
    final hub = HubHarness(tester);
    await hub.open();
    expect(
      tester.getSemantics(hub.next),
      isSemantics(
        label: '5 itens esperam você. Ir ao próximo',
        isButton: true,
        hasTapAction: true,
      ),
    );

    hub.emit(emptyGroups.copyWith(received: [caioInvite]));
    await hub.settle();

    expect(
      tester.getSemantics(hub.next),
      isSemantics(
        label: '1 item espera você. Ir até ele',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('com movimento reduzido, o cabeçalho só tem dois estados', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(reduceMotion: true);
    final expanded = tester.getTopLeft(hub.tab(_received)).dy;

    hub.positionOf(_received).jumpTo(20);
    await tester.pump();
    expect(tester.getTopLeft(hub.tab(_received)).dy, expanded);

    hub.positionOf(_received).jumpTo(30);
    await tester.pump();
    expect(tester.getTopLeft(hub.tab(_received)).dy, expanded - 53);
  });
}
