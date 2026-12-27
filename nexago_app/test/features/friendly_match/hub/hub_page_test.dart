import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_card.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_empty.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_skeleton.dart';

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

  testWidgets('cada grupo mostra os seus bilhetes, na ordem', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    expect(hub.titles(_received), ['Duda', 'Caio']);
    await hub.goTo(_sent);
    expect(hub.titles(_sent), ['Nanda, Rafa e Bia', 'Léo']);
    await hub.goTo(_games);
    expect(hub.titles(_games), ['Nanda, Léo e Duda', 'Rafa']);
    await hub.goTo(_history);
    expect(hub.titles(_history), ['Bia', 'Caio e Léo', 'Nanda']);
  });

  testWidgets('arrastar para o lado troca de grupo', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    await tester.dragFrom(const Offset(340, 600), const Offset(-260, 0));
    await hub.settle();

    expect(hub.current, _sent);
  });

  testWidgets('cada grupo guarda a sua posição de rolagem', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    await hub.scrollBy(120);
    final before = hub.positionOf(_received).pixels;
    await hub.goTo(_history);
    await hub.goTo(_received);

    expect(before, greaterThan(60));
    expect(hub.positionOf(_received).pixels, before);
  });

  testWidgets('"esperam você" percorre a fila, do urgente ao menos', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    const queue = [
      ('duda', _received),
      ('check', _games),
      ('caio', _received),
      ('vaga', _sent),
      ('rafa', _games),
      ('duda', _received),
    ];
    for (final (id, group) in queue) {
      await tester.tap(hub.next);
      await hub.settle(900);

      expect(hub.current, group, reason: id);
      expect(hub.ticketWidget(group, id).highlighted, isTrue, reason: id);
      await hub.settle(1100);
      expect(hub.ticketWidget(group, id).highlighted, isFalse, reason: id);
    }
  });

  testWidgets('"esperam você" rola o bilhete para baixo do cabeçalho', (
    tester,
  ) async {
    useScreen(tester, height: 600);
    final hub = HubHarness(tester);
    await hub.open();

    for (var i = 0; i < 3; i++) {
      await hub.tap(hub.next);
    }

    final top = tester.getTopLeft(hub.ticket(_received, 'caio')).dy;
    final controls = tester.getBottomLeft(hub.tab(_received)).dy;
    expect(top, greaterThanOrEqualTo(controls));
    expect(top, lessThan(controls + 60));
  });

  testWidgets('carregando, cada grupo mostra três bilhetes fantasma', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(groups: loadingGroups);

    for (final group in InviteHubGroup.values) {
      await hub.goTo(group);
      expect(
        find.descendant(
          of: hub.page(group),
          matching: find.byType(InviteTicketSkeleton),
        ),
        findsNWidgets(3),
      );
    }
    expect(find.byType(InviteEmptyTicket), findsNothing);
  });

  testWidgets('erro avisa sem mostrar o detalhe técnico', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(groups: failedGroups);

    for (final group in InviteHubGroup.values) {
      await hub.goTo(group);
      expect(
        find.descendant(
          of: hub.page(group),
          matching: find.text('Não foi possível carregar os convites.'),
        ),
        findsOneWidget,
      );
    }
    expect(find.textContaining('permission-denied'), findsNothing);
    expect(hub.next, findsNothing);
  });

  testWidgets('tudo vazio: bilhete em branco e "Como funciona" em Recebidos', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(groups: emptyGroups);

    expect(find.byType(InviteHowItWorks), findsOneWidget);
    for (final group in InviteHubGroup.values) {
      await hub.goTo(group);
      final empty = tester.widget<InviteEmptyTicket>(
        find.descendant(
          of: hub.page(group),
          matching: find.byType(InviteEmptyTicket),
        ),
      );
      expect(empty.group, group);
    }
    expect(
      find.descendant(
        of: hub.page(_history),
        matching: find.byType(InviteHowItWorks),
      ),
      findsNothing,
    );
  });

  testWidgets('só Recebidos vazio não explica como funciona', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(groups: scenarioGroups.copyWith(received: const []));

    expect(find.byType(InviteEmptyTicket), findsOneWidget);
    expect(find.byType(InviteHowItWorks), findsNothing);
  });

  testWidgets('"Encontrar atletas" abre a busca', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(groups: emptyGroups);

    await hub.tap(find.text('Encontrar atletas').first);

    expect(hub.visits, [AppRoutes.athleteDiscover]);
  });

  testWidgets('tocar no bilhete abre o detalhe do jogo', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    await tester.tapAt(
      tester.getTopLeft(hub.ticket(_received, 'duda')) + const Offset(60, 60),
    );
    await hub.settle();

    expect(hub.visits, ['/bora-jogar/duda']);
  });

  testWidgets('tocar num bilhete do Histórico abre o detalhe', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();
    await hub.goTo(_history);

    await hub.tap(hub.slot(_history, 'h-caio-leo'));

    expect(hub.visits, ['/bora-jogar/h-caio-leo']);
  });

  testWidgets('o prazo anda sozinho a cada minuto', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    var now = scenarioNow;
    await hub.open(clock: () => now);
    expect(hub.ticketWidget(_received, 'duda').view.urgency, 'restam 2h20');

    now = scenarioNow.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));

    expect(hub.ticketWidget(_received, 'duda').view.urgency, 'restam 2h19');
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('cabe em ${width.toInt()} com a fonte no máximo', (
      tester,
    ) async {
      useScreen(tester, width: width, height: 700, textScale: 2);
      final hub = HubHarness(tester);
      await hub.open();

      for (final group in InviteHubGroup.values) {
        await hub.goTo(group);
        await hub.scrollBy(300);
      }

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a escala de texto para em 1,3', (tester) async {
    useScreen(tester, textScale: 3);
    final hub = HubHarness(tester);
    await hub.open();

    final scaler = MediaQuery.textScalerOf(tester.element(hub.title));

    expect(scaler.scale(20), 26);
  });

  testWidgets('no tablet a coluna fica centrada', (tester) async {
    useScreen(tester, width: 834, height: 1194);
    final hub = HubHarness(tester);
    await hub.open();

    final ticket = tester.getRect(hub.ticket(_received, 'duda'));

    expect(ticket.center.dx, moreOrLessEquals(417));
    expect(ticket.width, 720 - 28);
    expect(tester.getSize(hub.page(_received)).width, 834);
    expect(
      tester.getTopLeft(find.bySemanticsLabel('Voltar')).dx,
      moreOrLessEquals(ticket.left),
    );
  });

  testWidgets('com movimento reduzido, a troca de grupo é direta', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(reduceMotion: true);

    await tester.tap(hub.next);
    await tester.pump();
    await tester.tap(hub.next);
    await tester.pump();
    await tester.pump();

    expect(hub.current, _games);
    expect(hub.ticketWidget(_games, 'check').highlighted, isTrue);
    await hub.settle(1200);
  });

  testWidgets('o bilhete encosta 14 px da borda e 12 px do próximo', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    final first = tester.getRect(hub.ticket(_received, 'duda'));
    final second = tester.getRect(hub.ticket(_received, 'caio'));

    expect(first.left, 14);
    expect(first.right, 376);
    expect(first.top, safeTop + 179);
    expect(second.top - first.bottom, 12);
    expect(find.byType(InviteTicket), findsWidgets);
  });
}
