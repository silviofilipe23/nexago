import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_models.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_card.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_empty.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_mini.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_skeleton.dart';

import 'ticket_test_support.dart';
import 'ticket_view_fixtures.dart';

/// Nada estoura: o `flutter_test` já reprova o teste que acusa estouro.
void main() {
  setUpAll(loadScoreboardFonts);

  const rank = PublicSandRank(code: 'MESTRE', division: 3, trackIndex: 10);
  const everyoneRanked = {
    'duda': rank,
    'caio': rank,
    'leo': rank,
    'rafa': rank,
    'maximiliano': rank,
  };

  Widget everything({InviteTicketPhase phase = InviteTicketPhase.idle}) {
    final taps = TicketTaps();
    return Column(
      children: [
        for (final view in [
          dudaTicket,
          caioTicket,
          waitingTicket,
          openSlotTicket,
          leoTicket,
          checkInTicket,
          rafaTicket,
          crowdedTicket,
          crowdedOrganizerTicket,
        ])
          taps.ticket(view, phase: phase),
        for (final view in [...historyTickets, crowdedTicket])
          InviteMiniTicket(view: view, onOpen: () {}),
        for (final group in InviteHubGroup.values)
          InviteEmptyTicket(group: group, onFindAthletes: () {}),
        const InviteHowItWorks(),
        const InviteTicketSkeleton(),
      ],
    );
  }

  for (final brightness in Brightness.values) {
    for (final width in [320.0, 390.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('cabe em $width, texto $scale, ${brightness.name}', (
          tester,
        ) async {
          await pumpTicket(
            tester,
            everything(),
            brightness: brightness,
            width: width,
            textScale: scale,
            ranks: everyoneRanked,
            reduceMotion: true,
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          await pumpTicket(
            tester,
            everything(phase: InviteTicketPhase.confirmed),
            brightness: brightness,
            width: width,
            textScale: scale,
            ranks: everyoneRanked,
            reduceMotion: true,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('nome longo fica em uma linha e o prazo não some em 320', (
    tester,
  ) async {
    await pumpTicket(
      tester,
      TicketTaps().ticket(crowdedTicket),
      width: 320,
      textScale: 1.3,
      reduceMotion: true,
    );

    final title = tester.getSize(find.text(crowdedTicket.title));
    expect(title.height, lessThan(30));
    final status = find.text(crowdedTicket.statusLabel);
    expect(
      tester.renderObject<RenderParagraph>(status).didExceedMaxLines,
      isFalse,
    );
    expect(
      tester.getRect(status).overlaps(tester.getRect(find.text('restam 5h45'))),
      isFalse,
    );
  });

  for (final view in [dudaTicket, caioTicket, openSlotTicket, rafaTicket]) {
    testWidgets(
        'objetivo e esporte inteiros em 320: ${view.subtitle}, '
        '${view.matchId}', (tester) async {
      await pumpTicket(
        tester,
        Column(
          children: [
            TicketTaps().ticket(view),
            InviteMiniTicket(view: view, onOpen: () {}),
          ],
        ),
        width: 320,
        textScale: 1.3,
        ranks: everyoneRanked,
        reduceMotion: true,
      );

      final subtitles = find.text(view.subtitle);
      expect(subtitles, findsNWidgets(2));
      for (final paragraph
          in tester.renderObjectList<RenderParagraph>(subtitles)) {
        expect(paragraph.didExceedMaxLines, isFalse);
      }
      final title = tester.getSize(find.text(view.title).first);
      expect(title.height, lessThan(30), reason: 'título em uma linha');
    });

    testWidgets('em 390 o subtítulo segue em uma linha: ${view.matchId}', (
      tester,
    ) async {
      await pumpTicket(
        tester,
        TicketTaps().ticket(view),
        ranks: everyoneRanked,
      );

      expect(tester.getSize(find.text(view.subtitle)).height, lessThan(20));
    });
  }

  testWidgets('em 390 o prazo e o tempo que resta dividem a mesma linha', (
    tester,
  ) async {
    await pumpTicket(tester, TicketTaps().ticket(dudaTicket));

    final status = tester.getCenter(find.text(dudaTicket.statusLabel));
    final urgency = tester.getCenter(find.text('restam 2h20'));
    expect(status.dy, moreOrLessEquals(urgency.dy, epsilon: 1));
  });

  testWidgets('texto que quebra não deixa uma palavra sozinha', (tester) async {
    await pumpTicket(
      tester,
      InviteEmptyTicket(group: InviteHubGroup.games, onFindAthletes: () {}),
    );

    const hint = 'Chame alguém para o seu próximo jogo.';
    final paragraph = tester.renderObject<RenderParagraph>(find.text(hint));
    final lastWord = paragraph.getBoxesForSelection(
      TextSelection(
        baseOffset: hint.indexOf('jogo'),
        extentOffset: hint.length,
      ),
    );
    expect(lastWord.single.left, greaterThan(0));
  });

  testWidgets('alvos de toque têm pelo menos 44 de altura', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpTicket(tester, TicketTaps().ticket(caioTicket));

    for (final label in ['Recusar', 'Aceitar convite', 'Sugerir 10:00']) {
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      expect(node.rect.height, greaterThanOrEqualTo(44), reason: label);
      expect(node.rect.width, greaterThanOrEqualTo(44), reason: label);
    }
    handle.dispose();
  });
}
