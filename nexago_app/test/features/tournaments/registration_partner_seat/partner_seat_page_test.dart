import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_partner_seat/partner_seat_flight.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_partner_seat/partner_seat_skeleton.dart';

import '../registration_spot/registration_terms_test_support.dart';
import 'partner_seat_test_support.dart';

const _invite = Key('partner-seat-invite');
const _inviteBand = Key('partner-seat-invite-band');
const _nobody = 'Nenhum atleta encontrado.';

void main() {
  setUpAll(loadSpotFonts);

  group('sentar no lugar', () {
    testWidgets('um toque em "Jogou com você" senta e outro esvazia', (
      tester,
    ) async {
      final search = FakeSeatSearch(const []);
      await pumpSeats(tester, search: search);
      expect(find.text('JOGOU COM VOCÊ'), findsOneWidget);

      await tapRecent(tester, 'carol');
      expect(find.text('Carol Duarte'), findsOneWidget);
      expect(find.text('Convidar Carol'), findsOneWidget);
      expect(find.text('Vaga e pagamento só depois do aceite'), findsOneWidget);

      await tapRecent(tester, 'carol');
      expect(find.text('Lugar aberto'), findsOneWidget);
      expect(find.byKey(_invite), findsNothing);
      expect(search.asked, isEmpty);
    });

    testWidgets('tocar em outra pessoa troca', (tester) async {
      await pumpSeats(tester);
      await tapRecent(tester, 'carol');
      await tapRecent(tester, 'ju');

      expect(find.text('Convidar Ju'), findsOneWidget);
      expect(find.text('Convidar Carol'), findsNothing);
    });

    testWidgets('tocar no lugar ocupado esvazia', (tester) async {
      await pumpSeats(tester);
      await tapRecent(tester, 'carol');
      await tester.tap(find.byKey(const Key('partner-seat-chosen')));
      await settleSpot(tester);

      expect(find.text('Lugar aberto'), findsOneWidget);
    });

    testWidgets('a escolhida continua no lugar quando a busca muda', (
      tester,
    ) async {
      final search = FakeSeatSearch(seatFound);
      await pumpSeats(tester, search: search);
      await typeSeat(tester, 'mar');
      await tapPerson(tester, 'mari');
      search.results = const [];
      await typeSeat(tester, 'rafa');
      await closeKeyboard(tester);

      expect(find.text(_nobody), findsOneWidget);
      expect(find.text('Convidar Mari'), findsOneWidget);
    });

    testWidgets('a linha diz o que o toque faz', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSeats(tester);
      await typeSeat(tester, 'mar');
      expect(
        find.bySemanticsLabel(RegExp('Pôr Maria Luísa no lugar aberto')),
        findsOneWidget,
      );

      await tapPerson(tester, 'mari');
      expect(
        find.bySemanticsLabel(RegExp('Trocar Mari por Maria Luísa')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Tirar Mari Costa do lugar')),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('o disco voa da lista até o lugar e pousa', (tester) async {
      await pumpSeats(tester, isStill: false);
      await tester.tap(find.byKey(const ValueKey('recent-carol')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(PartnerSeatFlyingDisc), findsOneWidget);

      await settleSpot(tester);
      expect(find.byType(PartnerSeatFlyingDisc), findsNothing);
      expect(find.text('Convidar Carol'), findsOneWidget);
    });

    testWidgets('com movimento reduzido vai direto', (tester) async {
      await pumpSeats(tester);
      await tester.tap(find.byKey(const ValueKey('recent-carol')));
      await tester.pump();

      expect(find.byType(PartnerSeatFlyingDisc), findsNothing);
      await settleSpot(tester);
    });

    testWidgets('o segundo toque de um toque duplo não envia', (tester) async {
      final server = FakeSeatServer();
      await pumpSeats(tester, server: server);
      await tester.tap(find.byKey(const ValueKey('recent-carol')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.byKey(_invite), warnIfMissed: false);
      await settleSpot(tester);

      expect(server.invited, isEmpty);
    });
  });

  group('busca', () {
    testWidgets('esperando, ninguém lê "nenhum atleta"', (tester) async {
      final search = FakeSeatSearch(const [])..pending = Completer();
      await pumpSeats(tester, search: search);
      await tester.enterText(seatSearchField, 'rafa');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(_nobody), findsNothing);
      expect(find.byType(PartnerSeatRowsSkeleton), findsOneWidget);

      await settleSpot(tester);
      expect(search.asked, ['rafa']);
      expect(find.text(_nobody), findsNothing);

      search.pending?.complete();
      await settleSpot(tester);
      expect(find.text(_nobody), findsOneWidget);
      expect(find.byType(PartnerSeatRowsSkeleton), findsNothing);
    });

    testWidgets('ninguém: o balão oferece o link e guardar a vaga', (
      tester,
    ) async {
      await pumpSeats(tester, search: FakeSeatSearch(const []));
      await typeSeat(tester, 'rafa');
      await closeKeyboard(tester);

      expect(find.text('Convidar por link'), findsOneWidget);
      expect(find.text('Guardar minha vaga'), findsOneWidget);
    });

    testWidgets('falha da busca não vira "nenhum atleta"', (tester) async {
      final search = FakeSeatSearch(seatFound)..failure = Exception('rede');
      await pumpSeats(tester, search: search);
      await typeSeat(tester, 'mar');
      expect(find.text(_nobody), findsNothing);
      expect(find.text('Não foi possível buscar agora.'), findsOneWidget);

      search.failure = null;
      await tester.tap(find.byKey(const Key('partner-seat-retry-search')));
      await settleSpot(tester);
      expect(find.text('Mari Costa'), findsOneWidget);
    });

    testWidgets('rolar a lista não fecha o teclado', (tester) async {
      await pumpSeats(tester);
      openKeyboard(tester);
      await typeSeat(tester, 'mar');
      await tester.drag(
        find.byKey(const ValueKey('person-malu')),
        const Offset(0, -80),
      );
      await settleSpot(tester);

      expect(
        tester.widget<TextField>(seatSearchField).focusNode?.hasFocus,
        isTrue,
      );
    });

    testWidgets('com o teclado, a faixa mostra o estado e convida', (
      tester,
    ) async {
      final server = FakeSeatServer();
      await pumpSeats(tester, server: server);
      await tapRecent(tester, 'carol');
      openKeyboard(tester);
      await typeSeat(tester, 'mar');

      expect(find.byKey(_invite), findsNothing);
      await tester.tap(find.byKey(_inviteBand));
      await tester.pump();
      expect(server.invited, ['carol']);
      await tester.pump(const Duration(seconds: 1));
      await settleSpot(tester);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('na equipe, quem já está ou foi convidada some da lista', (
      tester,
    ) async {
      await pumpSeats(
        tester,
        tournament: spotTournament(category: seatTeam),
        registrationId: seatTeamId,
        snapshot: seatRoster,
        invites: [seatInvite(seatJu)],
        search: FakeSeatSearch([seatCarol, seatJu, seatMari]),
      );
      expect(find.byKey(const ValueKey('recent-carol')), findsNothing);
      expect(find.byKey(const ValueKey('recent-ju')), findsNothing);
      expect(find.byKey(const ValueKey('recent-lua')), findsOneWidget);

      await typeSeat(tester, 'car');
      expect(find.byKey(const ValueKey('person-mari')), findsOneWidget);
      expect(find.byKey(const ValueKey('person-carol')), findsNothing);
      expect(find.byKey(const ValueKey('person-ju')), findsNothing);
    });

    testWidgets('quem declarou outro gênero sai, na busca e nos recentes', (
      tester,
    ) async {
      final rui = seatProfile('rui', 'Rui', 'Rui Dias', gender: 'Masculino');
      await pumpSeats(
        tester,
        search: FakeSeatSearch([rui, seatMari]),
        recents: [rui, seatCarol],
      );
      expect(find.byKey(const ValueKey('recent-rui')), findsNothing);

      await typeSeat(tester, 'rui');
      expect(find.byKey(const ValueKey('person-rui')), findsNothing);
      expect(find.byKey(const ValueKey('person-mari')), findsOneWidget);
    });
  });

  group('convite', () {
    testWidgets('enviando, tudo trava', (tester) async {
      final server = FakeSeatServer()..pending = Completer();
      await pumpSeats(tester, server: server);
      await tapRecent(tester, 'carol');
      await tapInvite(tester);
      expect(find.text('Enviando o convite'), findsOneWidget);

      await tester.tap(find.byKey(_invite), warnIfMissed: false);
      await tester.tap(
        find.byKey(const ValueKey('recent-ju')),
        warnIfMissed: false,
      );
      await settleSpot(tester);
      expect(server.invited, ['carol']);
      expect(find.text('Convidar Carol'), findsOneWidget);
      expect(tester.widget<TextField>(seatSearchField).enabled, isFalse);

      server.pending?.complete(server.result);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('enviado: mostra a despedida e só então segue', (tester) async {
      await pumpSeats(tester);
      await tapRecent(tester, 'carol');
      await tapInvite(tester);
      expect(find.text('Convite enviado para Carol.'), findsOneWidget);
      expect(find.text('Convite a caminho'), findsOneWidget);
      expect(find.text('rota: inscrição'), findsNothing);

      await tester.pump(const Duration(milliseconds: 600));
      await settleSpot(tester);
      expect(find.text('rota: inscrição'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('voltando depois do envio, o lugar está vazio de novo', (
      tester,
    ) async {
      await pumpSeats(tester);
      await tapRecent(tester, 'carol');
      await tapInvite(tester);
      await tester.pump(const Duration(seconds: 1));
      await settleSpot(tester);
      await tester.pump(const Duration(seconds: 1));

      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await settleSpot(tester);
      expect(find.text('Lugar aberto'), findsOneWidget);
      expect(find.text('Convite enviado para Carol.'), findsNothing);
    });

    testWidgets('falha: a frase fica na vaga e o botão tenta de novo', (
      tester,
    ) async {
      final server = FakeSeatServer()..failure = Exception('rede');
      await pumpSeats(tester, server: server);
      await tapRecent(tester, 'carol');
      await tapInvite(tester);

      expect(find.text('Não foi possível enviar o convite.'), findsOneWidget);
      expect(find.text('Convidar Carol de novo'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);

      server.failure = null;
      await tapInvite(tester);
      expect(server.invited, ['carol', 'carol']);
      expect(find.text('Convite enviado para Carol.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('trocar de pessoa limpa o erro', (tester) async {
      final server = FakeSeatServer()..failure = Exception('rede');
      await pumpSeats(tester, server: server);
      await tapRecent(tester, 'carol');
      await tapInvite(tester);
      await tapRecent(tester, 'ju');

      expect(find.text('Não foi possível enviar o convite.'), findsNothing);
      expect(find.text('Convidar Ju'), findsOneWidget);
    });

    testWidgets('recusa do servidor segue na página de aviso', (tester) async {
      const reason = 'Você já possui inscrição nesta categoria.';
      final server = FakeSeatServer()
        ..failure = TournamentPartnerInviteException(reason);
      await pumpSeats(tester, server: server);
      await tapRecent(tester, 'carol');
      await tapInvite(tester);
      await settleSpot(tester);

      expect(find.text(reason), findsOneWidget);
      expect(find.text('Convidar Carol de novo'), findsNothing);
      expect(find.text('rota: inscrição'), findsNothing);
    });

    testWidgets('voltar no meio da despedida não abre a próxima tela', (
      tester,
    ) async {
      await pumpSeats(tester);
      await tapRecent(tester, 'carol');
      await tester.tap(find.byKey(_invite));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 850));
      expect(find.text('Convite enviado para Carol.'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pump();
      // O relógio vence com a tela ainda saindo.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      await settleSpot(tester);

      expect(find.text('rota: torneio'), findsOneWidget);
      expect(find.text('rota: inscrição'), findsNothing);
    });

    testWidgets('dois toques em "Entendi" seguem uma vez só', (tester) async {
      final server = FakeSeatServer()..missingSteps = ['WhatsApp'];
      await pumpSeats(tester, server: server);
      await tapRecent(tester, 'carol');
      await tapInvite(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('rota: inscrição'), findsNothing);

      final understood = find.byKey(const Key('partner-seat-continue'));
      await tester.tap(understood);
      await tester.tap(understood, warnIfMissed: false);
      await settleSpot(tester);
      await tester.pump(const Duration(seconds: 1));
      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await settleSpot(tester);

      expect(find.text('Lugar aberto'), findsOneWidget);
    });

    testWidgets('sair durante a despedida não navega depois', (tester) async {
      await pumpSeats(tester);
      await tapRecent(tester, 'carol');
      await tapInvite(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));

      expect(tester.takeException(), isNull);
    });

    testWidgets('na equipe, o convite publicado não ocupa dois lugares', (
      tester,
    ) async {
      final published = seatInvite(seatLuana);
      final server = FakeSeatServer();
      final invites =
          StreamController<List<TournamentPartnerInvite>>.broadcast();
      addTearDown(invites.close);
      await pumpSeats(
        tester,
        tournament: spotTournament(category: seatTeam),
        registrationId: seatTeamId,
        snapshot: seatRoster,
        inviteStream: invites.stream,
        server: server,
      );
      await tapRecent(tester, 'lua');
      server.missingSteps = ['WhatsApp'];
      await tapInvite(tester);
      invites.add([published]);
      await settleSpot(tester);

      expect(find.text('Luana'), findsOneWidget);
      expect(find.text('Aberto'), findsOneWidget);
    });
  });

  group('variantes', () {
    testWidgets('dupla obrigatória: a nota no lugar de guardar a vaga', (
      tester,
    ) async {
      await pumpSeats(
        tester,
        tournament: spotTournament(category: seatPair, requireFormedPair: true),
      );

      expect(
        find.textContaining(
          'Este torneio exige dupla já formada.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('Guardar minha vaga'), findsNothing);
      expect(find.text('Por link'), findsOneWidget);
    });

    testWidgets('vaga guardada: nota verde e garantir pagando o integral', (
      tester,
    ) async {
      await pumpSeats(tester, registrationId: seatHeldId, snapshot: seatHeld);
      expect(find.text('Vaga reservada!'), findsOneWidget);
      expect(find.text('Guardar minha vaga'), findsNothing);

      await tester.tap(find.byKey(const Key('partner-seat-exit-payFull')));
      await settleSpot(tester);
      expect(find.text('rota: pagamento'), findsOneWidget);
    });

    testWidgets('sem parceiras anteriores, os outros caminhos crescem', (
      tester,
    ) async {
      await pumpSeats(tester, recents: const []);

      expect(find.text('JOGOU COM VOCÊ'), findsNothing);
      expect(find.text('OUTROS CAMINHOS'), findsOneWidget);
      expect(find.text('Convidar por link'), findsOneWidget);
    });

    testWidgets('equipe nunca fala em dupla', (tester) async {
      await pumpSeats(
        tester,
        tournament: spotTournament(category: seatTeam),
        registrationId: seatTeamId,
        snapshot: seatRoster,
        invites: [seatInvite(seatJu)],
      );
      await tapRecent(tester, 'lua');

      expect(find.text('Convidar para a equipe'), findsOneWidget);
      expect(find.text('Capitã'), findsOneWidget);
      expect(find.text('Pendente'), findsOneWidget);
      expect(find.textContaining(RegExp('[Dd]upla|[Pp]arceir')), findsNothing);
    });
  });
}
