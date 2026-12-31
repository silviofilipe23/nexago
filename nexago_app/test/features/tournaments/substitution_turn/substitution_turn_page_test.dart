import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';

import '../registration_spot/registration_terms_test_support.dart'
    show loadSpotFonts, settleSpot;
import 'substitution_turn_page_test_support.dart';
import 'substitution_turn_test_support.dart';

const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
const _done = 'A troca está valendo';

/// Anda o relógio da tela e o do teste juntos.
Future<void> _pass(
  WidgetTester tester,
  TurnHarness screen,
  Duration time,
) async {
  screen.now = screen.now.add(time);
  await tester.pump(time);
  await settleSpot(tester);
}

/// O convite muda no servidor.
Future<void> _answer(
  WidgetTester tester,
  TurnHarness screen,
  String status, {
  String? staleReason,
}) async {
  screen.invites.add(turnInvite(status: status, staleReason: staleReason));
  await settleSpot(tester);
}

void main() {
  setUpAll(loadSpotFonts);

  group('só o convite muda a cena', () {
    for (final (status, reason, text) in [
      ('accepted', null, _done),
      ('declined', null, 'Mari não'),
      ('expired', null, 'O convite'),
      ('cancelled', null, 'Troca'),
      ('stale', 'bracket_published', 'A chave foi'),
      ('stale', null, 'O convite não'),
    ]) {
      testWidgets('$status ${reason ?? ''} chega com a tela aberta', (
        tester,
      ) async {
        final screen = await pumpTurn(tester);
        expect(find.text('Mari viu'), findsOneWidget);

        await _answer(tester, screen, status, staleReason: reason);

        expect(find.text(text), findsOneWidget);
        expect(find.text('Mari viu'), findsNothing);
        expect(find.byKey(turnAskCancel), findsNothing);
      });
    }

    testWidgets('vence sozinho na hora certa, sem o convite mudar', (
      tester,
    ) async {
      final screen = await pumpTurn(
        tester,
        now: turnSentAt.add(const Duration(hours: 47, minutes: 59)),
      );
      expect(find.text('para responder'), findsOneWidget);

      await _pass(tester, screen, const Duration(seconds: 50));
      expect(find.text('para responder'), findsOneWidget);

      await _pass(tester, screen, const Duration(seconds: 11));
      expect(find.text('venceu'), findsOneWidget);
      expect(find.text('Chamar outra pessoa'), findsOneWidget);
    });

    testWidgets('lembrar e cancelar com sucesso não adiantam a cena', (
      tester,
    ) async {
      final screen = await pumpTurn(tester);

      await tapTurn(tester, turnAskCancel);
      await tapTurn(tester, turnCancel);

      expect(screen.server.cancelled, ['i1']);
      expect(find.text('Troca'), findsNothing);
      expect(find.text('Cancelando'), findsOneWidget);
    });
  });

  group('prazo', () {
    testWidgets('anda a cada minuto e corrige ao voltar do segundo plano', (
      tester,
    ) async {
      final screen = await pumpTurn(tester);
      expect(find.text('30 horas'), findsOneWidget);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      screen.now = screen.now.add(const Duration(hours: 3));
      await tester.pump(const Duration(minutes: 5));
      expect(find.text('30 horas'), findsOneWidget);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await settleSpot(tester);
      expect(find.text('27 horas'), findsOneWidget);

      await _pass(tester, screen, const Duration(minutes: 61));
      expect(find.text('26 horas'), findsOneWidget);
    });

    testWidgets('nunca fala em vaga reservada', (tester) async {
      await pumpTurn(tester);
      expect(
        find.textContaining(RegExp('vaga reservada', caseSensitive: false)),
        findsNothing,
      );
    });
  });

  group('visto', () {
    testWidgets('com hora; sem ela, quando foi enviado', (tester) async {
      final screen = await pumpTurn(tester, invite: turnInvite(hasSeen: false));
      expect(find.text('não viu'), findsOneWidget);
      expect(find.textContaining('Enviado ontem às 14:20'), findsOneWidget);

      screen.invites.add(turnInvite());
      await settleSpot(tester);
      expect(find.text('Mari viu'), findsOneWidget);
      expect(find.textContaining('ontem às 19:45'), findsOneWidget);
    });
  });

  group('lembrar', () {
    testWidgets('envia um só, avisa e passa para a mensagem', (tester) async {
      final server = FakeTurnServer(pending: Completer());
      final screen = await pumpTurn(tester, server: server);

      await tester.tap(find.byKey(turnPrimary));
      await tester.tap(find.byKey(turnPrimary));
      await settleSpot(tester);
      expect(find.text('Enviando'), findsOneWidget);
      await tester.tap(find.byKey(turnPrimary));
      await tester.pump();
      expect(server.reminded, ['i1']);

      server.pending!.complete();
      await settleSpot(tester);
      expect(find.text('Lembrete enviado'), findsWidgets);
      expect(screen.haptics, ['HapticFeedbackType.lightImpact']);

      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Chamar por mensagem'), findsOneWidget);
      expect(find.text('Próximo hoje às 14:20'), findsOneWidget);
      expect(server.reminded, ['i1']);
    });

    testWidgets('dentro das 6 horas manda mensagem; depois a ação volta '
        'sozinha', (tester) async {
      final shared = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(_shareChannel, (call) async {
          shared.add(call.arguments);
          return 'dev.fluttercommunity.plus/share/unavailable';
        });
      addTearDown(
        () => messenger.setMockMethodCallHandler(_shareChannel, null),
      );
      final screen = await pumpTurn(
        tester,
        invite: turnInvite(
          lastReminderAt: turnNow.subtract(
            const Duration(hours: 5, minutes: 59, seconds: 30),
          ),
        ),
      );

      await tapTurn(tester, turnPrimary);
      expect(screen.server.reminded, isEmpty);
      final sent = shared.single! as Map;
      expect(sent['text'], contains('Mari'));
      expect(sent['text'], contains('i1'));
      expect(sent['originWidth'], isNotNull);

      await _pass(tester, screen, const Duration(seconds: 31));
      expect(find.text('Lembrar Mari'), findsOneWidget);
    });

    testWidgets(
      'o "não" do servidor aparece na tela e dá para tentar de novo',
      (tester) async {
        final server = FakeTurnServer(
          remindError: TournamentPartnerInviteException(
            'Aguarde para lembrar novamente.',
          ),
        );
        await pumpTurn(tester, server: server);

        await tapTurn(tester, turnPrimary);
        expect(find.text('Aguarde para lembrar novamente.'), findsOneWidget);
        expect(find.text('Lembrete enviado'), findsNothing);

        server.remindError = null;
        expect(find.text('Tentar de novo'), findsOneWidget);
        await tapTurn(tester, turnPrimary);
        expect(server.reminded, ['i1', 'i1']);
        expect(find.text('Aguarde para lembrar novamente.'), findsNothing);
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets('falha sem explicação não mostra o erro técnico', (
      tester,
    ) async {
      await pumpTurn(
        tester,
        server: FakeTurnServer(remindError: StateError('socket 42')),
      );
      await tapTurn(tester, turnPrimary);
      expect(find.text('Não foi possível enviar o lembrete.'), findsOneWidget);
      expect(find.text('O convite continua valendo.'), findsOneWidget);
      expect(find.textContaining('socket'), findsNothing);
    });

    testWidgets('a resposta chega durante o envio: o erro não vale mais', (
      tester,
    ) async {
      final server = FakeTurnServer(
        pending: Completer(),
        remindError: TournamentPartnerInviteException('Já respondido.'),
      );
      final screen = await pumpTurn(tester, server: server);
      await tapTurn(tester, turnPrimary);
      await _answer(tester, screen, 'accepted');
      server.pending!.complete();
      await settleSpot(tester);
      expect(find.text(_done), findsOneWidget);
      expect(find.text('Já respondido.'), findsNothing);
    });
  });

  group('cancelar', () {
    testWidgets('pergunta antes; manter não chama nada', (tester) async {
      final screen = await pumpTurn(tester);
      await tapTurn(tester, turnAskCancel);
      expect(find.text('Cancelar a troca?'), findsOneWidget);

      await tapTurn(tester, turnKeep);
      expect(find.text('Cancelar a troca?'), findsNothing);
      expect(screen.server.cancelled, isEmpty);
    });

    testWidgets('cancelada, a cena muda na própria tela', (tester) async {
      final screen = await pumpTurn(tester);
      await tapTurn(tester, turnAskCancel);
      await tester.tap(find.byKey(turnCancel));
      await tester.tap(find.byKey(turnCancel), warnIfMissed: false);
      await settleSpot(tester);
      expect(screen.server.cancelled, ['i1']);

      await _answer(tester, screen, 'cancelled');
      expect(find.text('Cancelar a troca?'), findsNothing);
      expect(find.text('cancelada'), findsOneWidget);
      expect(find.text('Chamar outra pessoa'), findsOneWidget);
      expect(find.text('rota: origem'), findsNothing);
    });

    testWidgets('o erro fica no painel e dá para tentar de novo', (
      tester,
    ) async {
      final server = FakeTurnServer(
        cancelError: TournamentPartnerInviteException('Sem permissão.'),
      );
      await pumpTurn(tester, server: server);
      await tapTurn(tester, turnAskCancel);
      await tapTurn(tester, turnCancel);
      expect(find.text('Sem permissão.'), findsOneWidget);

      server.cancelError = StateError('socket 42');
      await tapTurn(tester, turnCancel);
      expect(
        find.text('Não foi possível cancelar. Tente de novo.'),
        findsOneWidget,
      );
      expect(server.cancelled, ['i1', 'i1']);
    });

    for (final (status, text) in [
      ('accepted', _done),
      ('declined', 'Mari não'),
    ]) {
      testWidgets('$status com o painel aberto vence', (tester) async {
        final screen = await pumpTurn(tester);
        await tapTurn(tester, turnAskCancel);
        await _answer(tester, screen, status);
        expect(find.text('Cancelar a troca?'), findsNothing);
        expect(find.text(text), findsOneWidget);
        expect(screen.server.cancelled, isEmpty);
      });

      testWidgets('$status durante a chamada vence, e o erro não aparece', (
        tester,
      ) async {
        final server = FakeTurnServer(
          pending: Completer(),
          cancelError: TournamentPartnerInviteException('Já respondido.'),
        );
        final screen = await pumpTurn(tester, server: server);
        await tapTurn(tester, turnAskCancel);
        await tapTurn(tester, turnCancel);
        await _answer(tester, screen, status);
        expect(find.text(text), findsOneWidget);

        server.pending!.complete();
        await settleSpot(tester);
        expect(find.text(text), findsOneWidget);
        expect(find.text('Já respondido.'), findsNothing);
      });
    }

    testWidgets('o voltar do sistema fecha o painel antes de sair', (
      tester,
    ) async {
      await pumpTurn(tester);
      await tapTurn(tester, turnAskCancel);
      await tester.binding.handlePopRoute();
      await settleSpot(tester);
      expect(find.text('Cancelar a troca?'), findsNothing);
      expect(find.text('Mari viu'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await settleSpot(tester);
      expect(find.text('rota: origem'), findsOneWidget);
    });
  });

  group('quem está olhando', () {
    testWidgets('quem não convidou não lembra nem cancela', (tester) async {
      await pumpTurn(tester, viewerUid: 'ana');
      expect(find.byKey(turnAskCancel), findsNothing);
      expect(find.textContaining('Lembrar'), findsNothing);
      expect(find.textContaining('avisa'), findsNothing);
    });

    testWidgets('quem saiu vai ao torneio; os nomes ficam mesmo sem a '
        'inscrição', (tester) async {
      final screen = await pumpTurn(
        tester,
        invite: turnInvite(replacedUid: 'bia', replacedName: 'Bia Martins'),
      );
      expect(find.text('Ana fica'), findsOneWidget);

      screen.registrations.add(const []);
      await settleSpot(tester);
      expect(find.text('Ana fica'), findsOneWidget);

      screen.invites.add(
        turnInvite(
          status: 'accepted',
          replacedUid: 'bia',
          replacedName: 'Bia Martins',
        ),
      );
      await settleSpot(tester);
      await settleSpot(tester);
      expect(find.text('Você saiu da dupla'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Ver inscrição'), findsNothing);

      await tapTurn(tester, turnPrimary);
      expect(find.text('rota: torneio {tournamentId: t1}'), findsOneWidget);
    });
  });

  group('venceu', () {
    testWidgets('convida de novo com os mesmos dados e segue o convite novo', (
      tester,
    ) async {
      final server = FakeTurnServer(pending: Completer());
      final screen = await pumpTurn(
        tester,
        server: server,
        invite: turnInvite(status: 'expired'),
      );
      await tester.tap(find.text('Convidar Mari de novo'));
      await settleSpot(tester);
      await tester.tap(find.byKey(turnPrimary));
      await tester.tap(find.byKey(turnSecondary));
      await settleSpot(tester);
      expect(find.text('Enviando'), findsOneWidget);
      expect(server.sent, [
        {
          'registrationId': 'reg',
          'replacedUid': 'ana',
          'replacedName': 'Ana Souza',
          'inviteeUid': 'mari',
          'inviteeName': 'Mari Costa',
          'inviterName': 'Bia Martins',
          'reason': 'lesao',
          'reasonNote': null,
        },
      ]);

      server.pending!.complete();
      server.pending = null;
      await settleSpot(tester);
      // O novo ainda não chegou: o vencido fica, ocupado.
      expect(find.text('Enviando'), findsOneWidget);
      expect(find.text('venceu'), findsOneWidget);

      screen.nextInvites.add(turnInvite(hasSeen: false));
      await settleSpot(tester);
      expect(find.text('venceu'), findsNothing);
      expect(find.text('30 horas'), findsOneWidget);

      await tapTurn(tester, turnPrimary);
      expect(server.reminded, ['i2']);
      await tester.pump(const Duration(seconds: 2));
      await tapTurn(tester, turnAskCancel);
      await tapTurn(tester, turnCancel);
      expect(server.cancelled, ['i2']);
    });

    testWidgets('o erro fica na tela e dá para tentar de novo', (tester) async {
      final server = FakeTurnServer(sendError: StateError('socket 42'));
      await pumpTurn(
        tester,
        server: server,
        invite: turnInvite(status: 'expired'),
      );
      await tapTurn(tester, turnPrimary);
      expect(find.text('O convite não saiu.'), findsOneWidget);

      server.sendError = TournamentPartnerInviteException('Já inscrito.');
      await tapTurn(tester, turnPrimary);
      expect(find.text('Já inscrito.'), findsOneWidget);
      expect(find.text('O convite não saiu.'), findsNothing);
      expect(server.sent, hasLength(2));
    });

    testWidgets('dá para chamar outra pessoa', (tester) async {
      await pumpTurn(tester, invite: turnInvite(status: 'expired'));
      await tapTurn(tester, turnSecondary);
      expect(find.textContaining('rota: escolha'), findsOneWidget);
    });
  });

  group('caminhos', () {
    testWidgets('aceita, "Ver inscrição" abre a do convite', (tester) async {
      await pumpTurn(
        tester,
        invite: turnInvite(status: 'accepted'),
        hasRegistration: false,
      );
      await tapTurn(tester, turnPrimary);
      expect(
        find.text('rota: inscrição {tournamentId: t1, registrationId: reg}'),
        findsOneWidget,
      );
    });

    for (final key in [turnPrimary, const Key('turn-open-seat')]) {
      testWidgets('recusou: $key leva ao wizard com a inscrição', (
        tester,
      ) async {
        await pumpTurn(tester, invite: turnInvite(status: 'declined'));
        await tapTurn(tester, key);
        expect(
          find.text(
            'rota: escolha {tournamentId: t1, registrationId: reg} sai ana',
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('sem a inscrição, só voltar', (tester) async {
      await pumpTurn(
        tester,
        invite: turnInvite(status: 'declined', attachRegistrationId: null),
        hasRegistration: false,
      );
      expect(find.text('Chamar outra pessoa'), findsNothing);
      expect(find.byKey(turnSecondary), findsNothing);
      await tapTurn(tester, turnPrimary);
      expect(find.text('rota: origem'), findsOneWidget);
    });

    testWidgets('chave publicada não chama outra pessoa', (tester) async {
      await pumpTurn(
        tester,
        invite: turnInvite(status: 'stale', staleReason: 'bracket_published'),
      );
      expect(find.text('Chamar outra pessoa'), findsNothing);
      expect(find.byKey(const Key('turn-open-seat')), findsNothing);
      await tapTurn(tester, turnPrimary);
      expect(find.textContaining('rota: inscrição'), findsOneWidget);
    });

    testWidgets('"Pagar" abre o pagamento desta inscrição', (tester) async {
      await pumpTurn(
        tester,
        registration: turnRegistration(isPaid: false),
        snapshot: turnSnapshot(isPaid: false),
      );
      await tapTurn(tester, const Key('turn-pay'));
      expect(
        find.text(
          'rota: pagamento {tournamentId: t1, categoryId: c1, '
          'registrationId: reg}',
        ),
        findsOneWidget,
      );
    });

    testWidgets('paga não oferece pagar', (tester) async {
      await pumpTurn(tester);
      expect(find.byKey(const Key('turn-pay')), findsNothing);
      expect(find.textContaining('180,00 pagos'), findsOneWidget);
    });

    for (final (key, uid) in [(turnIncoming, 'mari'), (turnLeaving, 'ana')]) {
      testWidgets('o disco de $uid abre o perfil', (tester) async {
        await pumpTurn(tester);
        await tapTurn(tester, key);
        expect(find.text('rota: perfil {userId: $uid}'), findsOneWidget);
      });
    }

    testWidgets('a seta volta; primeira da pilha, vai ao Competir', (
      tester,
    ) async {
      await pumpTurn(tester, isFirstRoute: true);
      await tester.tap(find.bySemanticsLabel(RegExp('^Voltar')).first);
      await settleSpot(tester);
      expect(find.text('rota: competir'), findsOneWidget);
    });
  });

  group('sem o convite', () {
    testWidgets('não encontrado, com Voltar', (tester) async {
      await pumpTurn(tester, hasInvite: false);
      expect(find.text('Convite não encontrado.'), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await settleSpot(tester);
      expect(find.text('rota: origem'), findsOneWidget);
    });

    testWidgets('erro da rede não é "não encontrado" e tenta de novo', (
      tester,
    ) async {
      await pumpTurn(tester, inviteError: Exception('rede'));
      expect(find.text('Convite não encontrado.'), findsNothing);
      expect(find.text('Não foi possível carregar o convite.'), findsOneWidget);
      await tester.tap(find.text('Tentar de novo'));
      await settleSpot(tester);
      expect(find.text('Mari viu'), findsOneWidget);
    });

    testWidgets('um tropeço da rede não tira o convite da tela', (
      tester,
    ) async {
      final screen = await pumpTurn(tester);
      screen.invites.addError(Exception('rede'));
      await settleSpot(tester);
      expect(find.text('Mari viu'), findsOneWidget);
    });
  });

  group('equipe', () {
    testWidgets('três discos, a contagem dos demais e o nome dela', (
      tester,
    ) async {
      await pumpTurn(
        tester,
        registration: turnRegistration(
          roster: const ['bia', 'ju', 'carol', 'ana', 'x', 'y'],
          teamSize: 6,
          teamName: 'Areia Forte',
        ),
      );
      expect(find.text('Ficam 5'), findsOneWidget);
      expect(find.text('+3'), findsOneWidget);
      expect(find.text('AREIA FORTE'), findsOneWidget);
      expect(find.textContaining('dupla'), findsNothing);
    });
  });
}
