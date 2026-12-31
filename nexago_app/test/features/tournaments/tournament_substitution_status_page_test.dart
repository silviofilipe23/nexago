// A troca depois do convite enviado: a espera, o cancelamento na própria tela
// e cada desfecho. As contas de prazo e os textos têm teste próprio; aqui o
// alvo é o que aparece, o que vai para o servidor e para onde a tela leva.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/partner_swap/follow/partner_swap_follow_pieces.dart';

import 'partner_swap/partner_swap_follow_test_support.dart';
import 'registration_spot/registration_terms_test_support.dart' show settleSpot;

void main() {
  /// O texto que a folha de compartilhar recebeu.
  List<String> listenToShare(WidgetTester tester) {
    final shared = <String>[];
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      shared.add((call.arguments as Map)['text'] as String);
      return 'ok';
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    return shared;
  }

  group('espera', () {
    testWidgets('diz quem falta, o prazo, o que segue e o dinheiro', (
      tester,
    ) async {
      await pumpSwapFollow(tester);

      expect(find.text('Falta Carol aceitar'), findsOneWidget);
      expect(find.text('42 horas'), findsOneWidget);
      expect(find.text('Bia e Mari'), findsOneWidget);
      expect(find.text('Ainda não abriu o convite'), findsOneWidget);
      expect(
        find.text('Mari só recebe aviso quando Carol aceitar'),
        findsOneWidget,
      );
      expect(find.textContaining('ninguém paga de novo'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('vale mais 42 horas')), findsOne);
    });

    testWidgets('sem a inscrição, não fala de dinheiro', (tester) async {
      await pumpSwapFollow(tester, registrations: Stream.value(const []));

      expect(find.text('Falta Carol aceitar'), findsOneWidget);
      expect(find.textContaining(r'R$'), findsNothing);
    });

    testWidgets('o tempo anda com a tela aberta, até vencer', (tester) async {
      var now = swapNow;
      await pumpSwapFollow(
        tester,
        invites: Stream.value(swapInvite(left: const Duration(minutes: 61))),
        clock: () => now,
      );
      expect(find.text('2 horas'), findsOneWidget);

      now = swapNow.add(const Duration(minutes: 2));
      await tester.pump(const Duration(minutes: 1));
      await settleSpot(tester);
      expect(find.text('1 hora'), findsOneWidget);

      now = swapNow.add(const Duration(minutes: 62));
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleSpot(tester);
      expect(find.bySemanticsLabel('O convite venceu'), findsOneWidget);
    });

    testWidgets('mandar mensagem leva o link do convite', (tester) async {
      final shared = listenToShare(tester);
      await pumpSwapFollow(tester);
      await tapSwap(tester, 'Mandar mensagem');

      expect(shared.single, contains('Fala, Carol!'));
      expect(shared.single, contains('/torneios-convite/i1'));
    });

    testWidgets('a busca de perfis nasce uma vez só', (tester) async {
      final count = RosterProviderCount();
      await pumpSwapFollow(tester, observer: count);
      expect(count.created, 1);
    });
  });

  group('lembrar', () {
    testWidgets('vai ao servidor e o botão descansa', (tester) async {
      final server = FakeSwapServer();
      await pumpSwapFollow(tester, server: server);
      await tapSwap(tester, 'Lembrar Carol');

      expect(server.reminded, ['i1']);
      expect(find.text('Lembrete enviado'), findsOneWidget);
      expect(find.text('Outro em 6 horas'), findsOneWidget);
      expect(find.text('Lembrar Carol'), findsNothing);
    });

    testWidgets('lembrete recente já abre descansando', (tester) async {
      await pumpSwapFollow(
        tester,
        invites: Stream.value(
          swapInvite(
            lastReminderAt: swapNow.subtract(const Duration(hours: 4)),
          ),
        ),
      );
      expect(find.text('Outro em 2 horas'), findsOneWidget);
    });

    testWidgets('a recusa do servidor aparece como ele disse', (tester) async {
      await pumpSwapFollow(
        tester,
        server: FakeSwapServer(
          error: TournamentPartnerInviteException(
            'Aguarde para lembrar novamente.',
          ),
        ),
      );
      await tapSwap(tester, 'Lembrar Carol');

      expect(find.text('Aguarde para lembrar novamente.'), findsOneWidget);
      expect(find.text('Lembrar Carol'), findsOneWidget);
    });

    testWidgets('um erro inesperado também avisa', (tester) async {
      await pumpSwapFollow(
        tester,
        server: FakeSwapServer(error: StateError('sem rede')),
      );
      await tapSwap(tester, 'Lembrar Carol');

      expect(find.textContaining('O lembrete não saiu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('cancelar', () {
    testWidgets('pergunta na própria tela, e manter desfaz', (tester) async {
      final server = FakeSwapServer();
      await pumpSwapFollow(tester, server: server);
      await tapSwap(tester, 'Cancelar troca');

      expect(find.text('Cancelar a troca?'), findsOneWidget);
      expect(find.textContaining('Bia e Mari seguem na dupla'), findsOneWidget);

      await tapSwap(tester, 'Manter convite');
      expect(find.text('Cancelar a troca?'), findsNothing);
      expect(server.cancelled, isEmpty);
    });

    testWidgets('o voltar do aparelho só desfaz a pergunta', (tester) async {
      await pumpSwapFollow(tester);
      await tapSwap(tester, 'Cancelar troca');
      await tester.binding.handlePopRoute();
      await settleSpot(tester);

      expect(find.text('Cancelar a troca?'), findsNothing);
      expect(find.text('Falta Carol aceitar'), findsOneWidget);
    });

    testWidgets('puxar o disco pede o cancelamento', (tester) async {
      await pumpSwapFollow(tester);
      await tester.drag(
        find.byKey(PartnerSwapFollowKeys.entering),
        const Offset(-120, 0),
      );
      await settleSpot(tester);
      expect(find.text('Cancelar a troca?'), findsOneWidget);
    });

    testWidgets('na tela baixa a pergunta aparece inteira', (tester) async {
      await pumpSwapFollow(
        tester,
        size: const Size(360, 640),
        safeArea: EdgeInsets.zero,
      );
      await tapSwap(tester, 'Cancelar troca');

      final note = tester.getRect(find.textContaining('deixa de valer'));
      final button = tester.getRect(find.text('Manter convite'));
      expect(note.bottom, lessThan(button.top));
    });

    testWidgets('confirmar leva de volta à escolha, com quem sai', (
      tester,
    ) async {
      final invites = StreamController<TournamentPartnerInvite?>()
        ..add(swapInvite());
      addTearDown(invites.close);
      final answer = Completer<void>();
      // O convite muda no banco antes de a resposta chegar.
      final server = FakeSwapServer(
        pending: answer,
        onCancel: () => invites.add(swapInvite(status: 'cancelled')),
      );
      await pumpSwapFollow(tester, invites: invites.stream, server: server);
      await tapSwap(tester, 'Cancelar troca');
      await tapSwap(tester, 'Cancelar troca');

      expect(server.cancelled, ['i1']);
      expect(find.text('Cancelando'), findsOneWidget);
      expect(find.bySemanticsLabel('A troca foi cancelada'), findsNothing);

      answer.complete();
      await settleSpot(tester);
      expect(find.text('rota: escolher reg mari'), findsOneWidget);
      expect(find.text('Troca cancelada'), findsOneWidget);
    });

    testWidgets('com erro, a tela fica e avisa', (tester) async {
      await pumpSwapFollow(
        tester,
        server: FakeSwapServer(error: StateError('sem rede')),
      );
      await tapSwap(tester, 'Cancelar troca');
      await tapSwap(tester, 'Cancelar troca');

      expect(find.textContaining('A troca não foi cancelada'), findsOneWidget);
      expect(find.text('Manter convite'), findsOneWidget);
    });
  });

  group('aceite', () {
    testWidgets('chega com a tela aberta e leva à inscrição', (tester) async {
      final invites = StreamController<TournamentPartnerInvite?>()
        ..add(swapInvite());
      addTearDown(invites.close);
      await pumpSwapFollow(tester, invites: invites.stream);

      invites.add(swapInvite(status: 'accepted'));
      await settleSpot(tester);
      expect(find.bySemanticsLabel('Agora é Bia e Carol'), findsOneWidget);
      expect(
        find.text('Mari e o organizador receberam o aviso'),
        findsOneWidget,
      );

      await tapSwap(tester, 'Ver inscrição');
      expect(find.text('rota: inscrição reg'), findsOneWidget);
    });

    testWidgets('com movimento, as peças andam sem erro até o aceite', (
      tester,
    ) async {
      final invites = StreamController<TournamentPartnerInvite?>()
        ..add(swapInvite());
      addTearDown(invites.close);
      await pumpSwapFollow(tester, invites: invites.stream, isStill: false);
      await tapSwap(tester, 'Cancelar troca');
      // O aceite chega com a pergunta aberta: ela sai da frente.
      invites.add(swapInvite(status: 'accepted'));
      await settleSpot(tester);
      await settleSpot(tester);

      expect(find.text('Cancelar a troca?'), findsNothing);
      expect(find.text('Ver inscrição'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('quem deu o próprio lugar perde a inscrição e vê o torneio', (
      tester,
    ) async {
      final invites = StreamController<TournamentPartnerInvite?>()
        ..add(swapInvite(replacedUid: 'bia'));
      final registrations = StreamController<List<MyTournamentRegistration>>()
        ..add([swapRegistration()]);
      addTearDown(invites.close);
      addTearDown(registrations.close);
      await pumpSwapFollow(
        tester,
        invites: invites.stream,
        registrations: registrations.stream,
      );

      invites.add(swapInvite(replacedUid: 'bia', status: 'accepted'));
      registrations.add(const []);
      await settleSpot(tester);
      expect(find.bySemanticsLabel('Agora é Mari e Carol'), findsOneWidget);
      expect(find.text('Ver inscrição'), findsNothing);

      await tapSwap(tester, 'Ver torneio');
      expect(find.text('rota: torneio t1'), findsOneWidget);
    });

    testWidgets('a mensagem para quem entrou não pede aceite', (tester) async {
      final shared = listenToShare(tester);
      await pumpSwapFollow(
        tester,
        invites: Stream.value(swapInvite(status: 'accepted')),
      );
      await tapSwap(tester, 'Mandar mensagem para Carol');

      expect(shared.single, contains('A troca foi confirmada'));
      expect(shared.single, isNot(contains('torneios-convite')));
    });
  });

  group('sem troca', () {
    testWidgets('recusou: só dá para escolher outra pessoa', (tester) async {
      await pumpSwapFollow(
        tester,
        invites: Stream.value(swapInvite(status: 'declined')),
      );
      expect(find.bySemanticsLabel('Carol não aceitou'), findsOneWidget);
      expect(find.text('Convidar Carol de novo'), findsNothing);
      expect(find.textContaining('receberam o aviso'), findsNothing);

      await tapSwap(tester, 'Escolher outra pessoa');
      expect(find.text('rota: escolher reg mari'), findsOneWidget);
    });

    testWidgets('cancelada em outro aparelho', (tester) async {
      await pumpSwapFollow(
        tester,
        invites: Stream.value(swapInvite(status: 'cancelled')),
      );
      expect(find.bySemanticsLabel('A troca foi cancelada'), findsOneWidget);
    });

    testWidgets('com a inscrição cancelada, não diz que a vaga segue', (
      tester,
    ) async {
      await pumpSwapFollow(
        tester,
        invites: Stream.value(swapInvite(status: 'cancelled')),
        registrations: Stream.value(const []),
      );
      expect(find.textContaining('segue na dupla'), findsNothing);

      await tapSwap(tester, 'Voltar');
      expect(find.text('rota: origem'), findsOneWidget);
    });

    testWidgets('quem ia sair já saiu por outro caminho', (tester) async {
      await pumpSwapFollow(
        tester,
        invites: Stream.value(swapInvite(status: 'stale')),
        registrations: Stream.value([
          swapRegistration(uids: const ['bia', 'ju']),
        ]),
      );

      expect(find.text('Este convite não vale mais.'), findsOneWidget);
      expect(find.textContaining('segue na dupla'), findsNothing);
      expect(find.text('Escolher outra pessoa'), findsOneWidget);
    });

    testWidgets('convidar de novo não aceita um segundo toque', (tester) async {
      final server = FakeSwapServer();
      await pumpSwapFollow(
        tester,
        invites: Stream.value(swapInvite(left: const Duration(hours: -1))),
        server: server,
      );
      await tapSwap(tester, 'Convidar Carol de novo');
      expect(find.text('Convidar Carol de novo'), findsNothing);
      await tester.tap(find.text('Enviando o convite'), warnIfMissed: false);
      await settleSpot(tester);

      expect(server.sent, hasLength(1));
    });

    testWidgets('venceu: convida de novo com os mesmos dados e segue o novo', (
      tester,
    ) async {
      final server = FakeSwapServer();
      await pumpSwapFollow(
        tester,
        invites: Stream.value(
          swapInvite(
            left: const Duration(hours: -1),
            reason: 'lesao',
            reasonNote: 'Joelho',
          ),
        ),
        nextInvites: Stream.value(
          swapInvite(id: 'i2', left: const Duration(hours: 48)),
        ),
        server: server,
      );
      await tapSwap(tester, 'Convidar Carol de novo');

      expect(server.sent.single, {
        'registrationId': 'reg',
        'replacedUid': 'mari',
        'replacedName': 'Mari Costa',
        'inviteeUid': 'carol',
        'inviteeName': 'Carol Duarte',
        'inviterName': 'Bia Martins',
        'reason': 'lesao',
        'reasonNote': 'Joelho',
      });
      expect(find.text('Falta Carol aceitar'), findsOneWidget);
      expect(find.text('48 horas'), findsOneWidget);

      await tapSwap(tester, 'Lembrar Carol');
      expect(server.reminded, ['i2']);
    });
  });

  group('sem convite', () {
    testWidgets('não encontrado tem saída', (tester) async {
      await pumpSwapFollow(tester, invites: Stream.value(null));
      expect(find.bySemanticsLabel('Convite não encontrado'), findsOneWidget);

      await tapSwap(tester, 'Voltar');
      expect(find.text('rota: origem'), findsOneWidget);
    });

    testWidgets('erro de leitura dá para tentar de novo', (tester) async {
      await pumpSwapFollow(tester, invites: Stream.error(StateError('x')));
      expect(find.text('Tentar de novo'), findsOneWidget);
    });

    testWidgets('sem nada embaixo, voltar leva a Competir', (tester) async {
      await pumpSwapFollow(
        tester,
        invites: Stream.value(null),
        isFirstRoute: true,
      );
      await tapSwap(tester, 'Voltar');
      expect(find.text('rota: competir'), findsOneWidget);
    });
  });
}
