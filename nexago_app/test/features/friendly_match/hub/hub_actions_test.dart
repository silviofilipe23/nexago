import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/features/friendly_match/data/friendly_match_service.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_card.dart';

import '../../tournaments/category_scoreboard/sheet_test_support.dart';
import 'hub_scenario.dart';
import 'hub_test_support.dart';

const _received = InviteHubGroup.received;
const _sent = InviteHubGroup.sent;
const _games = InviteHubGroup.games;

class _FakeUsers implements UsersRepository {
  @override
  Future<List<AppUserProfile>> searchAthletesByKeywords(
    String term, {
    int max = 15,
  }) async =>
      const [
        AppUserProfile(uid: 'nanda', fullName: 'Nanda Prado'),
        AppUserProfile(uid: 'ines', fullName: 'Ines Prado'),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await loadScoreboardFonts();
  });

  /// O servidor já moveu o convite da Duda para Enviados.
  final afterAccept = scenarioGroups.copyWith(
    received: [caioInvite],
    sent: [dudaAccepted, ...scenarioSent],
  );

  group('aceitar', () {
    testWidgets('confirma no lugar e só depois o bilhete sai', (tester) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();

      await tester.tap(hub.button(_received, 'duda', 'Aceitar convite'));
      await tester.pump();
      hub.emit(afterAccept);
      await hub.settle(600);

      expect(hub.service.calls, ['accept duda']);
      expect(hub.analytics.of(#logFriendlyMatchInviteAccepted), hasLength(1));
      expect(hub.ids(_received), ['duda', 'caio']);
      expect(
        hub.ticketWidget(_received, 'duda').phase,
        InviteTicketPhase.confirmed,
      );
      expect(find.byType(SnackBar), findsNothing);

      await hub.settle(2400);
      expect(hub.ids(_received), ['caio']);
      await hub.goTo(_sent);
      expect(hub.ids(_sent), ['duda', 'vaga', 'leo']);
    });

    testWidgets('enquanto confirma, o destino ainda não conta o jogo', (
      tester,
    ) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      Finder count(InviteHubGroup group, String value) =>
          find.descendant(of: hub.tab(group), matching: find.text(value));

      await tester.tap(hub.button(_received, 'duda', 'Aceitar convite'));
      await tester.pump();
      hub.emit(afterAccept);
      await hub.settle(600);
      expect(count(_received, '2'), findsOneWidget);
      expect(count(_sent, '2'), findsOneWidget);
      expect(
        find.descendant(of: hub.next, matching: find.text('4')),
        findsOneWidget,
      );

      await hub.settle(2600);
      expect(count(_received, '1'), findsOneWidget);
      expect(count(_sent, '3'), findsOneWidget);
    });

    testWidgets('o servidor responder antes da chamada não tira o bilhete', (
      tester,
    ) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      final gate = hub.service.gate = Completer<void>();

      await tester.tap(hub.button(_received, 'duda', 'Aceitar convite'));
      await tester.pump();
      expect(hub.ticketWidget(_received, 'duda').busy, isTrue);
      expect(hub.ticketWidget(_received, 'caio').busy, isFalse);
      hub.emit(afterAccept);
      await hub.settle(300);
      expect(hub.ids(_received), ['duda', 'caio']);

      gate.complete();
      await hub.settle(300);
      expect(
        hub.ticketWidget(_received, 'duda').phase,
        InviteTicketPhase.confirmed,
      );
      await hub.settle(3000);
    });

    testWidgets('com falha, avisa e devolve o bilhete ao normal', (
      tester,
    ) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      hub.service.failWith = const FriendlyMatchActionException(
        'Este convite já expirou.',
      );

      await hub.tap(hub.button(_received, 'duda', 'Aceitar convite'));

      final ticket = hub.ticketWidget(_received, 'duda');
      expect(find.text('Este convite já expirou.'), findsOneWidget);
      expect(ticket.phase, InviteTicketPhase.idle);
      expect(ticket.busy, isFalse);
      expect(hub.analytics.of(#logFriendlyMatchInviteAccepted), isEmpty);
    });

    testWidgets('erro inesperado vira uma frase, sem detalhe', (tester) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      hub.service.failWith = StateError('socket fechado');

      await hub.tap(hub.button(_received, 'duda', 'Aceitar convite'));

      expect(find.text('Não foi possível concluir a ação.'), findsOneWidget);
      expect(find.textContaining('socket'), findsNothing);
    });

    testWidgets('toque duplo aceita uma vez só', (tester) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      final gate = hub.service.gate = Completer<void>();

      final accept = hub.ticketWidget(_received, 'duda').onAccept;
      accept?.call();
      accept?.call();
      await tester.pump();

      expect(hub.service.calls, ['accept duda']);
      gate.complete();
      await hub.settle(3200);
    });

    testWidgets('com movimento reduzido, espera e some sem deslizar', (
      tester,
    ) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open(reduceMotion: true);
      final left = tester.getTopLeft(hub.ticket(_received, 'duda')).dx;

      await tester.tap(hub.button(_received, 'duda', 'Aceitar convite'));
      await tester.pump();
      hub.emit(afterAccept);
      await tester.pump(const Duration(milliseconds: 2300));
      expect(tester.getTopLeft(hub.ticket(_received, 'duda')).dx, left);

      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump();
      expect(hub.ids(_received), ['caio']);
    });

    testWidgets('sair da tela no meio não deixa nada para trás', (
      tester,
    ) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      final gate = hub.service.gate = Completer<void>();
      await tester.tap(hub.button(_received, 'duda', 'Aceitar convite'));
      await tester.pump();

      await hub.tap(find.byKey(const Key('hub-back')));
      gate.complete();
      await hub.settle();

      expect(tester.takeException(), isNull);
      expect(hub.analytics.of(#logFriendlyMatchInviteAccepted), hasLength(1));
    });
  });

  testWidgets('recusar tira o bilhete e avisa', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();

    await tester.tap(hub.button(_received, 'duda', 'Recusar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getTopLeft(hub.ticket(_received, 'duda')).dx, lessThan(14));
    await hub.settle();

    expect(hub.service.calls, ['decline duda']);
    expect(find.text('Convite recusado.'), findsOneWidget);
    expect(hub.ids(_received), ['caio']);
  });

  testWidgets('sugerir outro horário abre a folha já nele e envia', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();
    await hub.scrollBy(400);

    await hub.tap(hub.button(_received, 'caio', 'Sugerir 10:00'));
    expect(find.textContaining('10:00'), findsWidgets);
    expect(hub.service.calls, isEmpty);
    await hub.tap(find.text('Enviar contraproposta'));

    expect(hub.service.calls, ['counter caio ${DateTime(2026, 12, 27, 10)} -']);
    expect(find.text('Contraproposta enviada.'), findsOneWidget);
    expect(hub.ids(_received), ['duda']);
  });

  testWidgets('fechar a folha de horário não envia nada', (tester) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open();
    await hub.scrollBy(400);
    await hub.tap(hub.button(_received, 'caio', 'Sugerir 10:00'));

    await tester.tapAt(const Offset(195, 40));
    await hub.settle();

    expect(hub.service.calls, isEmpty);
    expect(hub.ids(_received), ['duda', 'caio']);
  });

  testWidgets('repor vaga convida quem foi escolhido, sem repetir ninguém', (
    tester,
  ) async {
    useScreen(tester);
    final hub = HubHarness(tester);
    await hub.open(
      overrides: [usersRepositoryProvider.overrideWithValue(_FakeUsers())],
    );
    await hub.goTo(_sent);

    await hub.tap(hub.button(_sent, 'vaga', 'Repor vaga'));
    expect(find.text('Convidar para a vaga'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'prado');
    await hub.settle();
    expect(find.text('Nanda Prado'), findsNothing);
    await hub.tap(find.text('Ines Prado'));

    expect(hub.service.calls, ['fill vaga 2 ines']);
    expect(find.text('Convite enviado para Ines Prado.'), findsOneWidget);
  });

  group('check-in', () {
    testWidgets('faz o check-in; o último avisa que todo mundo chegou', (
      tester,
    ) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      await hub.goTo(_games);
      hub.service.checkInCompletes = true;

      await hub.tap(hub.button(_games, 'check', 'Fazer check-in'));

      expect(hub.service.calls, ['checkIn check']);
      expect(hub.analytics.of(#logFriendlyMatchCheckedIn), hasLength(1));
      expect(find.text('Todo mundo fez check-in!'), findsOneWidget);
    });

    testWidgets('enquanto falta gente, não avisa', (tester) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      await hub.goTo(_games);

      await hub.tap(hub.button(_games, 'check', 'Fazer check-in'));

      expect(find.byType(SnackBar), findsNothing);
      expect(hub.ticketWidget(_games, 'check').busy, isFalse);
    });
  });

  group('avaliar', () {
    Future<HubHarness> review(WidgetTester tester, {Object? failure}) async {
      useScreen(tester);
      final hub = HubHarness(tester);
      await hub.open();
      await hub.goTo(_games);
      await hub.scrollBy(300);
      hub.service.failWith = failure;

      await hub.tap(hub.button(_games, 'rafa', 'Avaliar Rafa'));
      expect(find.text('Como foi jogar com Rafa?'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.star_outline_rounded).at(3));
      await tester.pump();
      await hub.tap(find.text('Enviar avaliação'));
      return hub;
    }

    testWidgets('envia a nota e o botão some', (tester) async {
      final hub = await review(tester);

      expect(hub.service.calls, ['review rafa rafa 4']);
      expect(hub.analytics.of(#logFriendlyMatchReviewSubmitted), hasLength(1));
      expect(
        find.text(
          'Avaliação enviada. Fica oculta até a outra pessoa avaliar.',
        ),
        findsOneWidget,
      );
      expect(hub.ticketWidget(_games, 'rafa').view.action, isNull);
    });

    testWidgets('se já tinha avaliado, avisa e o botão some', (tester) async {
      final hub = await review(
        tester,
        failure: const FriendlyMatchActionException(
          'Você já avaliou esta pessoa.',
        ),
      );

      expect(find.text('Você já avaliou esta pessoa.'), findsOneWidget);
      expect(hub.ticketWidget(_games, 'rafa').view.action, isNull);
      expect(hub.analytics.of(#logFriendlyMatchReviewSubmitted), isEmpty);
    });
  });
}
