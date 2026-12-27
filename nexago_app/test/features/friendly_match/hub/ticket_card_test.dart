import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_models.dart';
import 'package:nexago_app/features/athlete/presentation/sand_rank/widgets/sand_rank_emblem.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_card.dart';

import 'ticket_test_support.dart';
import 'ticket_view_fixtures.dart';

void main() {
  setUpAll(loadScoreboardFonts);

  Future<TicketTaps> open(
    WidgetTester tester,
    InviteTicketView view, {
    bool busy = false,
    InviteTicketPhase phase = InviteTicketPhase.idle,
    bool reduceMotion = false,
    Map<String, PublicSandRank> ranks = const {},
  }) async {
    final taps = TicketTaps();
    await pumpTicket(
      tester,
      taps.ticket(view, busy: busy, phase: phase),
      reduceMotion: reduceMotion,
      ranks: ranks,
    );
    return taps;
  }

  Finder richText(String text) => find.textContaining(text, findRichText: true);

  group('blocos', () {
    testWidgets('convite de grupo mostra recado, vagas e as duas respostas', (
      tester,
    ) async {
      await open(tester, dudaTicket);

      for (final text in [
        'Responda até 17:00', 'restam 2h20', 'Hoje', '18:00', 'Areia Norte',
        'sáb, 26 dez', 'Duda', 'Amistoso · Beach tennis', '94%', 'compatível',
        '“Falta gente pra fechar a quadra. Bora?”', 'Você', 'Faltam 2 vagas',
        '1/3 confirmados · Léo vai jogar', 'Recusar', 'Aceitar convite', //
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Sugerir 10:00'), findsNothing);
    });

    testWidgets('convite 1:1 mostra o horário alternativo e nada de vagas', (
      tester,
    ) async {
      await open(tester, caioTicket);

      expect(find.text('Também pode dom 10:00'), findsOneWidget);
      expect(find.text('Horário que Caio ofereceu'), findsOneWidget);
      expect(find.text('Sugerir 10:00'), findsOneWidget);
      expect(find.text('Faltam 2 vagas'), findsNothing);
      expect(find.textContaining('restam'), findsNothing);
    });

    testWidgets('bilhete à espera mostra a nota lateral e nenhum botão', (
      tester,
    ) async {
      await open(tester, waitingTicket);

      expect(find.text('2/3 confirmados'), findsOneWidget);
      expect(find.text('Você e Léo vão jogar'), findsOneWidget);
      expect(find.text('Recusar'), findsNothing);
      expect(find.text('Aceitar convite'), findsNothing);
      expect(find.textContaining('“'), findsNothing);
    });

    testWidgets('vaga a repor mostra a pilha, a nota e o botão único', (
      tester,
    ) async {
      await open(tester, openSlotTicket);

      for (final initial in ['N', 'R', 'B']) {
        expect(find.text(initial), findsOneWidget);
      }
      expect(richText('Faltam 2 vagas. Rafa não respondeu.'), findsOneWidget);
      expect(find.text('Repor vaga'), findsOneWidget);
      expect(find.text('compatível'), findsNothing);
    });

    testWidgets('grupo grande resume os rostos que não cabem', (tester) async {
      await open(tester, crowdedOrganizerTicket);

      expect(find.text('+2'), findsOneWidget);
    });

    testWidgets('elo aparece só para quem o contrato aponta', (tester) async {
      const rank = PublicSandRank(
        code: 'DESAFIANTE',
        division: 2,
        trackIndex: 4,
      );
      await open(tester, dudaTicket, ranks: const {'duda': rank});
      await tester.pump();
      expect(find.byType(SandRankEmblem), findsOneWidget);

      await open(tester, openSlotTicket, ranks: const {'nanda': rank});
      await tester.pump();
      expect(find.byType(SandRankEmblem), findsNothing);
    });

    testWidgets('elo desligado não aparece', (tester) async {
      await open(tester, dudaTicket);
      await tester.pump();

      expect(find.byType(SandRankEmblem), findsNothing);
    });
  });

  group('toques', () {
    testWidgets('o bilhete abre o detalhe', (tester) async {
      final taps = await open(tester, dudaTicket);

      await tester.tap(find.text('Hoje'));
      await tester.tap(find.text('Duda'));

      expect(taps.open, 2);
      expect(taps.accept + taps.decline, 0);
      await settle(tester);
    });

    testWidgets('Recusar e Aceitar não abrem o detalhe', (tester) async {
      final taps = await open(tester, dudaTicket);

      await tester.tap(find.text('Recusar'));
      await tester.tap(find.text('Aceitar convite'));

      expect((taps.decline, taps.accept, taps.open), (1, 1, 0));
      await settle(tester);
    });

    testWidgets('horário alternativo e botão único avisam quem usa', (
      tester,
    ) async {
      final caio = await open(tester, caioTicket);
      await tester.tap(find.text('Sugerir 10:00'));
      expect((caio.alternative, caio.open), (1, 0));

      final checkIn = await open(tester, checkInTicket);
      await tester.tap(find.text('Fazer check-in'));
      expect((checkIn.action, checkIn.open), (1, 0));
      await settle(tester);
    });

    testWidgets('ocupado trava os botões, sem abrir o detalhe por eles', (
      tester,
    ) async {
      final taps = await open(tester, caioTicket);
      final before = tester.getSize(find.byType(InviteTicket));
      final busy = await open(tester, caioTicket, busy: true);

      for (final label in ['Recusar', 'Aceitar convite', 'Sugerir 10:00']) {
        await tester.tap(find.text(label));
      }

      expect(tester.getSize(find.byType(InviteTicket)), before);
      expect(taps.accept, 0);
      expect(
        (busy.accept, busy.decline, busy.alternative, busy.open),
        (0, 0, 0, 0),
      );
      await tester.tap(find.text('Amanhã'));
      expect(busy.open, 1);
      await settle(tester);
    });

    testWidgets('ocupado trava o botão único', (tester) async {
      final taps = await open(tester, checkInTicket, busy: true);

      await tester.tap(find.text('Fazer check-in'));

      expect((taps.action, taps.open), (0, 0));
      await settle(tester);
    });

    testWidgets('segurar um botão encolhe só ele, não o bilhete', (
      tester,
    ) async {
      await open(tester, dudaTicket);
      final ticket = tester.getRect(find.text('Hoje'));

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Recusar')),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(find.text('Hoje')), ticket);

      await gesture.up();
      await settle(tester);
      final onTicket = await tester.startGesture(ticket.center);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(find.text('Hoje')).width, lessThan(ticket.width));
      await onTicket.cancel();
      await settle(tester);
    });
  });

  group('aceito', () {
    testWidgets('troca recado e botões pela confirmação', (tester) async {
      final taps = await open(tester, dudaTicket);
      final before = tester.getSize(find.byType(InviteTicket)).height;

      await pumpTicket(
        tester,
        taps.ticket(dudaTicket, phase: InviteTicketPhase.confirmed),
      );
      await tester.pump(const Duration(milliseconds: 200));
      final halfway = tester.getSize(find.byType(InviteTicket)).height;
      await settle(tester);
      final after = tester.getSize(find.byType(InviteTicket)).height;

      expect(find.text('Presença confirmada'), findsOneWidget);
      expect(find.text('Presença confirmada!'), findsOneWidget);
      expect(find.text('Falta 1 vaga para fechar o jogo.'), findsOneWidget);
      for (final gone in [
        'Recusar', 'Aceitar convite', 'restam 2h20', 'Responda até 17:00',
        '“Falta gente pra fechar a quadra. Bora?”', 'Faltam 2 vagas', //
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(after, lessThan(before));
      expect(halfway, inExclusiveRange(after, before));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a linha das vagas já conta quem aceitou', (tester) async {
      final taps = await open(tester, dudaTicket);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      await pumpTicket(
        tester,
        taps.ticket(dudaTicket, phase: InviteTicketPhase.confirmed),
      );
      await settle(tester);

      expect(find.text('Falta 1 vaga'), findsOneWidget);
      expect(
        find.text('Você e Léo vão jogar'),
        findsOneWidget,
      );
      expect(find.text('1/3 confirmados · Léo vai jogar'), findsNothing);
      // Os selos de Léo e de "Você", mais o carimbo do painel.
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(3));
    });

    testWidgets('na última vaga ficam só os rostos e quem vai jogar', (
      tester,
    ) async {
      await open(tester, lastSlotTicket, phase: InviteTicketPhase.confirmed);

      expect(find.text('Falta 1 vaga'), findsNothing);
      expect(find.text('Você'), findsOneWidget);
      expect(
        find.text('Você e Léo vão jogar'),
        findsOneWidget,
      );
      expect(find.text('Deu match!'), findsOneWidget);
    });

    testWidgets('volta aos botões se a resposta falhar', (tester) async {
      final taps = await open(
        tester,
        dudaTicket,
        phase: InviteTicketPhase.confirmed,
      );
      await pumpTicket(tester, taps.ticket(dudaTicket));
      await settle(tester);

      expect(find.text('Aceitar convite'), findsOneWidget);
      expect(find.text('Presença confirmada!'), findsNothing);
    });

    testWidgets('com movimento reduzido aparece direto', (tester) async {
      final taps = await open(tester, dudaTicket, reduceMotion: true);

      await pumpTicket(
        tester,
        taps.ticket(dudaTicket, phase: InviteTicketPhase.confirmed),
        reduceMotion: true,
      );

      expect(find.text('Presença confirmada!'), findsOneWidget);
      expect(find.text('Aceitar convite'), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('leitura de tela', () {
    testWidgets('o bilhete é um botão e as respostas são nós próprios', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final taps = await open(tester, dudaTicket);

      final ticket = find.bySemanticsLabel(dudaTicket.semanticLabel);
      expect(
        tester.getSemantics(ticket),
        isSemantics(isButton: true, hasTapAction: true),
      );
      for (final label in ['Recusar', 'Aceitar convite']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
        );
      }
      for (final silent in ['Hoje', 'Duda', 'Você', 'D', 'Faltam 2 vagas']) {
        expect(find.bySemanticsLabel(silent), findsNothing, reason: silent);
      }
      tester.semantics.tap(find.semantics.byLabel('Aceitar convite'));
      expect((taps.accept, taps.open), (1, 0));
      handle.dispose();
    });

    testWidgets('ocupado, as respostas são lidas como desativadas', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester, dudaTicket, busy: true);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Aceitar convite')),
        isSemantics(isButton: true, isEnabled: false, hasTapAction: false),
      );
      handle.dispose();
    });

    testWidgets('a confirmação é anunciada', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, dudaTicket, phase: InviteTicketPhase.confirmed);

      expect(
        tester.getSemantics(
          find.bySemanticsLabel(
            'Presença confirmada! Falta 1 vaga para fechar o jogo.',
          ),
        ),
        isSemantics(isLiveRegion: true),
      );
      handle.dispose();
    });
  });

  testWidgets('o destaque acende e apaga sozinho', (tester) async {
    final taps = await open(tester, dudaTicket);
    await pumpTicket(tester, taps.ticket(dudaTicket, highlighted: true));

    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.hasRunningAnimations, isTrue);
    await settle(tester);

    expect(tester.hasRunningAnimations, isFalse);
  });
}
