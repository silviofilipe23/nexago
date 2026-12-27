import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_empty.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_mini.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_skeleton.dart';

import 'ticket_test_support.dart';
import 'ticket_view_fixtures.dart';

void main() {
  setUpAll(loadScoreboardFonts);

  group('histórico', () {
    testWidgets('mostra dia, pessoas, estado, objetivo e local', (
      tester,
    ) async {
      await pumpTicket(
        tester,
        InviteMiniTicket(view: historyTickets.first, onOpen: () {}),
      );

      for (final text in [
        'sáb', '19', 'dez', 'Bia', 'Concluído', 'Amistoso · Beach tennis',
        '17:00 · Arena Beira Lago', //
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('é um botão só, com a leitura do contrato', (tester) async {
      final handle = tester.ensureSemantics();
      var opened = 0;
      final view = historyTickets.first;
      await pumpTicket(
        tester,
        InviteMiniTicket(view: view, onOpen: () => opened++),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel(view.semanticLabel)),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(find.bySemanticsLabel('Bia'), findsNothing);
      await tester.tap(find.text('19'));
      expect(opened, 1);
      await settle(tester);
      handle.dispose();
    });
  });

  group('vazio', () {
    const texts = {
      InviteHubGroup.received: [
        'Nenhum convite por aqui',
        'Bora jogar?',
        'Quando alguém te chamar para jogar, o convite aparece aqui.',
        'Não precisa esperar: encontre um atleta do seu nível.',
      ],
      InviteHubGroup.sent: [
        'Nenhum convite enviado',
        'Chame alguém',
        'Encontre um atleta do seu nível e chame para jogar.',
        'Você escolhe o dia, a hora e a arena.',
      ],
      InviteHubGroup.games: [
        'Nenhum jogo marcado',
        'Quadra livre',
        'Convites aceitos viram jogos e aparecem aqui e na sua agenda.',
        'Chame alguém para o seu próximo jogo.',
      ],
      InviteHubGroup.history: [
        'Sem histórico ainda',
        'Dia de estreia',
        'Seus jogos concluídos ficam registrados aqui.',
        'O primeiro entra assim que você jogar.',
      ],
    };

    for (final MapEntry(key: group, value: lines) in texts.entries) {
      testWidgets('${group.label} diz a sua frase', (tester) async {
        var found = 0;
        await pumpTicket(
          tester,
          InviteEmptyTicket(group: group, onFindAthletes: () => found++),
        );

        for (final line in lines) {
          expect(find.text(line), findsOneWidget, reason: line);
        }
        final button = find.text('Encontrar atletas');
        if (group == InviteHubGroup.history) {
          expect(button, findsNothing);
          expect(find.text('Você'), findsNothing);
        } else {
          await tester.tap(button);
          expect(found, 1);
        }
        await settle(tester);
      });
    }

    testWidgets('Encontrar atletas é um botão na leitura de tela', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpTicket(
        tester,
        InviteEmptyTicket(
          group: InviteHubGroup.received,
          onFindAthletes: () {},
        ),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Encontrar atletas')),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(find.bySemanticsLabel('Você'), findsNothing);
      handle.dispose();
    });
  });

  testWidgets('como funciona traz os três passos na ordem', (tester) async {
    await pumpTicket(tester, const InviteHowItWorks());

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Chame'), lessThan(top('Feche o jogo')));
    expect(top('Feche o jogo'), lessThan(top('Jogue e avalie')));
    expect(find.text('Escolha quem, o dia, a hora e a arena'), findsOneWidget);
    expect(find.text('Todo mundo aceitou, ele vai para Jogos'), findsOneWidget);
    expect(find.text('Check-in na hora, nota depois do jogo'), findsOneWidget);
  });

  testWidgets('esqueleto não tem texto e é lido como carregando', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpTicket(tester, const InviteTicketSkeleton());

    expect(find.byType(Text), findsNothing);
    expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('esqueleto fica parado com movimento reduzido', (tester) async {
    await pumpTicket(tester, const InviteTicketSkeleton(), reduceMotion: true);

    expect(tester.hasRunningAnimations, isFalse);
  });
}
