import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/partner_swap/partner_swap_roster.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';

import 'partner_swap/partner_swap_choose_test_support.dart';
import 'partner_swap/partner_swap_follow_test_support.dart';
import 'registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts, settleSpot;

const _team = ['bia', 'mari', 'ju', 'lu'];

MyTournamentRegistration _reg({
  required List<String> uids,
  String genderType = '',
  bool partnerPending = false,
  int? teamSize,
}) => MyTournamentRegistration(
  registrationId: 'reg',
  tournamentId: 't1',
  tournamentName: 'Open de Verão Areia Viva',
  dateLabel: '16 jan',
  statusLabel: 'Confirmada',
  isPaid: true,
  partnerPending: partnerPending,
  categoryId: 'c1',
  participantUids: uids,
  captainUid: 'bia',
  teamSize: teamSize,
  category: TournamentCategoryOffer(
    id: 'c1',
    name: 'Mista',
    entryFee: 180,
    genderType: genderType,
  ),
);

class _NoWhatsAppServer extends FakeSwapServer {
  @override
  Future<TournamentOrganizerContact> organizerContact(String _) async =>
      const TournamentOrganizerContact(
        name: 'Organização',
        whatsappPhone: '',
        email: '',
      );
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settleSpot(tester);
}

void main() {
  setUpAll(loadSpotFonts);

  group('dupla', () {
    testWidgets('abre com a outra pessoa saindo e os recentes à mão', (
      tester,
    ) async {
      await pumpSwapChoose(tester);

      expect(find.text('Mari sai'), findsOneWidget);
      expect(_key('tray-carol'), findsOneWidget);
      expect(_key('partner-swap-send'), findsNothing);
    });

    testWidgets('quem já está na inscrição não aparece nos recentes', (
      tester,
    ) async {
      await pumpSwapChoose(tester, recents: const ['mari', 'bia', 'carol']);

      expect(_key('tray-mari'), findsNothing);
      expect(_key('tray-bia'), findsNothing);
      expect(_key('tray-carol'), findsOneWidget);
    });

    testWidgets('manda motivo e recado, e abre o acompanhamento', (
      tester,
    ) async {
      final server = FakeSwapServer();
      await pumpSwapChoose(tester, server: server);

      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-reason');
      await tapSwapKey(tester, 'reason-lesao');
      await tester.enterText(_key('partner-swap-note'), ' Torceu o pé. ');
      await tapSwapKey(tester, 'partner-swap-reason-done');
      expect(find.text('Motivo: Lesão'), findsOneWidget);
      await tapSwapKey(tester, 'partner-swap-send');

      expect(server.sent, [
        {
          'registrationId': 'reg',
          'replacedUid': 'mari',
          'replacedName': 'Mari Costa',
          'inviteeUid': 'carol',
          'inviteeName': 'Carol Duarte',
          'inviterName': 'Bia Martins',
          'reason': 'lesao',
          'reasonNote': 'Torceu o pé.',
        },
      ]);
      expect(find.text('rota: convite t1 i2'), findsOneWidget);
    });

    testWidgets('dando o próprio lugar, o convite leva o nome de verdade', (
      tester,
    ) async {
      final server = FakeSwapServer();
      await pumpSwapChoose(tester, server: server);

      await tapSwapKey(tester, 'partner-swap-other-leaves');
      expect(find.text('Você sai'), findsOneWidget);
      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-send');

      expect(server.sent.single['replacedUid'], 'bia');
      expect(server.sent.single['replacedName'], 'Bia Martins');
      expect(server.sent.single['reason'], isNull);
      expect(server.sent.single['reasonNote'], isNull);
    });

    testWidgets('trocar quem sai limpa o motivo e mantém quem entra', (
      tester,
    ) async {
      final server = FakeSwapServer();
      await pumpSwapChoose(tester, server: server);

      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-reason');
      await tapSwapKey(tester, 'reason-lesao');
      await tester.enterText(_key('partner-swap-note'), 'Torceu o pé.');
      await tapSwapKey(tester, 'partner-swap-reason-done');
      await tapSwapKey(tester, 'partner-swap-other-leaves');
      expect(find.text('Dizer o motivo'), findsOneWidget);
      await tapSwapKey(tester, 'partner-swap-send');

      expect(server.sent.single['inviteeUid'], 'carol');
      expect(server.sent.single['reason'], isNull);
      expect(server.sent.single['reasonNote'], isNull);
    });

    testWidgets('na mista, trocar quem sai tira quem não cabe mais', (
      tester,
    ) async {
      await pumpSwapChoose(
        tester,
        registration: _reg(uids: const ['bia', 'beto'], genderType: 'mixed'),
        known: const {'bia', 'beto'},
      );
      // No lugar dele só cabe um homem: os recentes são todas mulheres.
      expect(_key('tray-carol'), findsNothing);

      await tapSwapKey(tester, 'partner-swap-other-leaves');
      await tapSwapKey(tester, 'tray-carol');
      expect(_key('partner-swap-send'), findsOneWidget);

      await tapSwapKey(tester, 'partner-swap-other-leaves');
      expect(_key('partner-swap-send'), findsNothing);
      expect(find.text('Beto sai'), findsOneWidget);
    });

    testWidgets('segurar e arrastar até o lugar escolhe a pessoa', (
      tester,
    ) async {
      await pumpSwapChoose(tester);

      final finger = await tester.startGesture(
        tester.getCenter(find.text('CD')),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await finger.moveTo(const Offset(250, 380));
      await tester.pump();
      await finger.moveTo(const Offset(250, 300));
      await tester.pump();
      await finger.up();
      await settleSpot(tester);

      expect(find.text('Convidar Carol'), findsOneWidget);
    });

    testWidgets('com animação, a pessoa voa até o lugar e assenta', (
      tester,
    ) async {
      await pumpSwapChoose(tester, isStill: false);

      await tester.tap(_key('tray-carol'));
      await tester.pump();
      expect(_key('flight-carol'), findsOneWidget);
      await settleSpot(tester);

      expect(_key('flight-carol'), findsNothing);
      expect(find.text('Convidar Carol'), findsOneWidget);
    });

    testWidgets('desfazer devolve o lugar vazio', (tester) async {
      await pumpSwapChoose(tester);

      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-undo');

      expect(_key('partner-swap-send'), findsNothing);
      expect(find.text('Mari sai'), findsOneWidget);
    });
  });

  group('busca', () {
    testWidgets('acha, tira quem já está na inscrição e escolhe', (
      tester,
    ) async {
      final search = FakeSwapSearch([swapProfile('mari'), swapProfile('nina')]);
      await pumpSwapChoose(tester, search: search);

      await searchSwap(tester, 'nina');
      expect(search.queries, ['nina']);
      expect(_key('result-mari'), findsNothing);
      await tapSwapKey(tester, 'result-nina');

      expect(find.text('Convidar Nina'), findsOneWidget);
    });

    testWidgets('quando falha, tentar de novo busca outra vez', (tester) async {
      final search = FakeSwapSearch([swapProfile('nina')])
        ..error = StateError('sem rede');
      await pumpSwapChoose(tester, search: search);
      await searchSwap(tester, 'nina');
      expect(_key('result-nina'), findsNothing);

      search.error = null;
      await tapSwapKey(tester, 'partner-swap-retry-search');

      expect(_key('result-nina'), findsOneWidget);
    });
  });

  group('envio', () {
    testWidgets('a recusa do servidor fica na tela, e dá para tentar de novo', (
      tester,
    ) async {
      final server = FakeSwapServer(
        error: TournamentPartnerInviteException(
          'Carol já está nesta categoria.',
        ),
      );
      await pumpSwapChoose(tester, server: server);
      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-send');
      expect(find.text('Carol já está nesta categoria.'), findsOneWidget);

      server.error = null;
      await tapSwapKey(tester, 'partner-swap-send-again');

      expect(server.sent, hasLength(2));
      expect(find.text('rota: convite t1 i2'), findsOneWidget);
    });

    testWidgets('enquanto envia, nada troca e não dá para sair', (
      tester,
    ) async {
      final gate = Completer<void>();
      final server = FakeSwapServer(pending: gate);
      await pumpSwapChoose(tester, server: server);
      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-send');

      await tester.tap(find.text('Enviando o convite'), warnIfMissed: false);
      await tester.tap(_key('tray-dani'), warnIfMissed: false);
      await _back(tester);
      expect(find.text('Enviando o convite'), findsOneWidget);
      expect(server.sent, hasLength(1));

      gate.complete();
      await settleSpot(tester);
      expect(find.text('rota: convite t1 i2'), findsOneWidget);
    });
  });

  group('voltar', () {
    testWidgets('fecha o motivo, depois a busca, e só então sai', (
      tester,
    ) async {
      await pumpSwapChoose(tester);
      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-reason');

      await _back(tester);
      expect(_key('partner-swap-reason-done'), findsNothing);
      expect(find.text('Convidar Carol'), findsOneWidget);

      await searchSwap(tester, 'nina');
      await _back(tester);
      expect(find.text('Convidar Carol'), findsOneWidget);

      await _back(tester);
      expect(find.text('rota: origem'), findsOneWidget);
    });
  });

  group('equipe', () {
    testWidgets('primeiro aponta quem sai; quem criou não dá o lugar', (
      tester,
    ) async {
      final server = FakeSwapServer();
      await pumpSwapChoose(
        tester,
        registration: swapTeam(_team),
        server: server,
      );
      expect(find.text('Toque em quem não vai jogar'), findsOneWidget);
      expect(find.text('Você fica'), findsOneWidget);
      expect(_key('partner-seat-search'), findsNothing);

      await tester.tap(_key('piece-bia'), warnIfMissed: false);
      await settleSpot(tester);
      expect(find.text('Toque em quem não vai jogar'), findsOneWidget);

      await tapSwapKey(tester, 'piece-ju');
      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-send');
      expect(server.sent.single['replacedUid'], 'ju');
    });

    testWidgets('quem não criou a equipe não troca', (tester) async {
      await pumpSwapChoose(
        tester,
        registration: swapTeam(_team),
        myUid: 'mari',
      );

      expect(find.textContaining('quem criou a equipe'), findsOneWidget);
      expect(find.text('Toque em quem não vai jogar'), findsNothing);
    });
  });

  group('de outra tela', () {
    testWidgets('já chega com quem sai e quem entra', (tester) async {
      await pumpSwapChoose(
        tester,
        start: PartnerSwapStart(
          leavingUid: 'bia',
          entering: partnerSwapPerson('dani', swapProfile('dani'), sport: ''),
        ),
      );

      expect(find.text('Convidar Dani'), findsOneWidget);
      expect(find.text('Carol joga'), findsNothing);
    });

    testWidgets('quem saía e não está mais na inscrição é esquecido', (
      tester,
    ) async {
      await pumpSwapChoose(
        tester,
        start: const PartnerSwapStart(leavingUid: 'ju'),
      );

      expect(find.text('Mari sai'), findsOneWidget);
    });
  });

  group('sem troca', () {
    testWidgets('com as chaves publicadas, manda falar com o organizador', (
      tester,
    ) async {
      await pumpSwapChoose(tester, registration: swapPublished());

      expect(find.text('Falar com o organizador'), findsOneWidget);
      expect(_key('partner-seat-search'), findsNothing);
    });

    testWidgets('organizador sem WhatsApp: a tela diz, em vez de calar', (
      tester,
    ) async {
      await pumpSwapChoose(
        tester,
        registration: swapPublished(),
        server: _NoWhatsAppServer(),
      );
      await tapSwapKey(tester, 'partner-swap-organizer');

      expect(
        find.text('O organizador não deixou um WhatsApp.'),
        findsOneWidget,
      );
    });

    testWidgets('as chaves saem com a tela aberta', (tester) async {
      final feed = StreamController<List<MyTournamentRegistration>>();
      addTearDown(feed.close);
      await pumpSwapChoose(tester, registrations: feed.stream);
      expect(find.text('Mari sai'), findsNothing);

      feed.add([swapRegistration()]);
      await settleSpot(tester);
      await tapSwapKey(tester, 'tray-carol');
      feed.add([swapPublished()]);
      await settleSpot(tester);

      expect(find.text('Falar com o organizador'), findsOneWidget);
    });

    testWidgets('inscrição que não existe mais tem volta', (tester) async {
      await pumpSwapChoose(tester, registrations: Stream.value(const []));
      await tester.tap(find.text('Voltar'));
      await settleSpot(tester);

      expect(find.text('rota: origem'), findsOneWidget);
    });

    testWidgets('lugar aberto é convite, e não troca', (tester) async {
      await pumpSwapChoose(
        tester,
        registration: _reg(uids: const ['bia'], partnerPending: true),
      );

      expect(find.textContaining('lugar aberto'), findsOneWidget);
    });
  });

  testWidgets('sem conseguir ler os nomes, a troca não abre', (tester) async {
    await pumpSwapChoose(tester, known: const {});

    expect(find.text('Tentar de novo'), findsOneWidget);
    expect(_key('tray-carol'), findsNothing);
  });

  testWidgets('a busca de perfis nasce uma vez só', (tester) async {
    final count = RosterProviderCount();
    await pumpSwapChoose(tester, observer: count);
    await tapSwapKey(tester, 'tray-carol');

    expect(count.created, 1);
  });

  for (final (name, size, scale) in [
    ('tela pequena com fonte grande', const Size(320, 568), 1.3),
    ('tablet', const Size(820, 1180), 1.0),
  ]) {
    testWidgets('cabe em $name', (tester) async {
      await pumpSwapChoose(
        tester,
        size: size,
        safeArea: const EdgeInsets.only(top: 24),
        textScale: scale,
        registration: swapTeam(_team),
      );
      await tapSwapKey(tester, 'piece-mari');
      await tapSwapKey(tester, 'tray-carol');
      await tapSwapKey(tester, 'partner-swap-reason');

      expect(tester.takeException(), isNull);
    });
  }
}
