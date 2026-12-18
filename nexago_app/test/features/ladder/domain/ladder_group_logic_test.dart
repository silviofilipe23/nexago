import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/ladder/domain/ladder_calendar.dart';
import 'package:nexago_app/features/ladder/domain/ladder_group.dart';
import 'package:nexago_app/features/ladder/domain/ladder_group_logic.dart';
import 'package:nexago_app/features/ladder/domain/ladder_labels.dart';

import '../support/ladder_fixtures.dart';

void main() {
  final window = ladderRoundWindow(roundStart, 21)!;

  group('ladderRoundWindow (horário de Brasília)', () {
    test('prazos da rodada de 21 dias que começa na segunda', () {
      expect(window.startsAt, DateTime.utc(2027, 2, 1, 3));
      expect(window.proposalDeadline, DateTime.utc(2027, 2, 6, 3));
      expect(window.scheduleDeadline, DateTime.utc(2027, 2, 8, 3));
      expect(window.endsAt, DateTime.utc(2027, 2, 22, 3));
      expect(window.closesAt, DateTime.utc(2027, 2, 22, 15));
    });

    test('o 1º do grupo fixa a data só no 6º e no 7º dia', () {
      expect(window.canFixAt(sp(2, 5, 23, 59)), isFalse);
      expect(window.canFixAt(sp(2, 6)), isTrue);
      expect(window.canFixAt(sp(2, 7, 23, 59)), isTrue);
      expect(window.canFixAt(sp(2, 8)), isFalse);
    });

    test('data inválida não tem prazo', () {
      expect(ladderRoundWindow('2027-02-30', 21), isNull);
      expect(ladderRoundWindow('', 21), isNull);
    });

    test('rótulos de prazo mostram o último dia, não a meia-noite seguinte',
        () {
      expect(ladderDeadlineDayLabel(window.proposalDeadline), 'sex, 05/02');
      expect(ladderDeadlineDayLabel(window.scheduleDeadline), 'dom, 07/02');
      expect(ladderDateTimeLabel(sp(2, 6, 19)), 'sáb, 06/02 às 19:00');
    });
  });

  group('LadderGroup.fromMap', () {
    test('lê atletas, rodízio, propostas e W.O. em lista', () {
      final g = testGroup(
        proposals: [
          proposal('p1', 'u4', sp(2, 6, 19),
              answers: {'u1': 'yes', 'u2': 'no'}),
        ],
        walkovers: [
          {'uid': 'u3', 'reason': 'no_answer'},
        ],
      );
      expect(g.athleteIds, ['u1', 'u2', 'u3', 'u4']);
      expect(g.nameOf('u3'), 'Cris Melo');
      expect(g.firstNameOf('u3'), 'Cris');
      expect(g.games, hasLength(3));
      expect(g.games.first.sideA, ['u1', 'u4']);
      final p = g.proposals.single;
      expect(p.answerOf('u4'), LadderAnswer.yes, reason: 'o autor aceita');
      expect(p.answerOf('u1'), LadderAnswer.yes);
      expect(p.answerOf('u2'), LadderAnswer.no);
      expect(p.answerOf('u3'), isNull);
      expect(g.walkovers, {'u3': LadderWalkoverReason.noAnswer});
    });

    test('doc vazio não quebra', () {
      final g = LadderGroup.fromMap('x', const {});
      expect(g.athleteIds, isEmpty);
      expect(g.resultStatus, LadderResultStatus.none);
      expect(g.fixed, isNull);
    });
  });

  group('groupStepFor', () {
    LadderGroupStep? step(LadderGroup g, String uid, DateTime now) =>
        groupStepFor(g, uid, window, now);

    test('quem não é do grupo não tem passo', () {
      expect(step(testGroup(), 'zz', sp(2, 2)), isNull);
    });

    test('sem proposta: quem marca propõe; os outros aguardam', () {
      final g = testGroup();
      expect(step(g, 'u4', sp(2, 2)), LadderGroupStep.proposeDate);
      expect(step(g, 'u1', sp(2, 2)), LadderGroupStep.waitProposal);
    });

    test('proposta sem resposta minha: responder', () {
      final g = testGroup(proposals: [proposal('p1', 'u4', sp(2, 6, 19))]);
      expect(step(g, 'u2', sp(2, 3)), LadderGroupStep.answer);
      expect(step(g, 'u4', sp(2, 3)), LadderGroupStep.waitSchedule);
    });

    test('dias 6 e 7 sem consenso: o 1º do grupo fixa', () {
      final g = testGroup(
        proposals: [
          proposal('p1', 'u4', sp(2, 9, 19),
              answers: {'u1': 'yes', 'u2': 'no'}),
        ],
      );
      expect(step(g, 'u1', sp(2, 5)), LadderGroupStep.waitSchedule);
      expect(step(g, 'u1', sp(2, 6, 10)), LadderGroupStep.fixDate);
      expect(step(g, 'u2', sp(2, 6, 10)), LadderGroupStep.waitSchedule);
      expect(step(g, 'u3', sp(2, 6, 10)), LadderGroupStep.answer);
    });

    test('com o 1º em W.O. não há passo de fixar (o grupo não joga)', () {
      final g = testGroup(
        proposals: [proposal('p1', 'u4', sp(2, 9, 19))],
        walkovers: [
          {'uid': 'u1', 'reason': 'organizer'},
        ],
      );
      expect(step(g, 'u2', sp(2, 6, 10)), LadderGroupStep.walkover);
    });

    test('data fixada: aguarda o jogo e depois lança o placar', () {
      final g = testGroup(
        proposals: [proposal('p1', 'u4', sp(2, 6, 19))],
        fixed: {'proposalId': 'p1', 'by': 'consensus'},
      );
      expect(step(g, 'u2', sp(2, 6, 18)), LadderGroupStep.waitGame);
      expect(step(g, 'u2', sp(2, 6, 19)), LadderGroupStep.reportResult);
      expect(canReportResult(g, 'u2', sp(2, 6, 18)), isFalse);
      expect(canReportResult(g, 'u2', sp(2, 6, 21)), isTrue);
    });

    test('placar lançado: os outros conferem por 24h; quem lançou aguarda', () {
      final g = testGroup(
        resultStatus: 'reported',
        reportedBy: 'u2',
        reportedAt: sp(2, 6, 22),
        sets: playedSets,
      );
      expect(step(g, 'u1', sp(2, 7, 21)), LadderGroupStep.checkResult);
      expect(canContest(g, 'u1', sp(2, 7, 21)), isTrue);
      expect(step(g, 'u2', sp(2, 7, 21)), LadderGroupStep.resultReported);
      expect(canContest(g, 'u2', sp(2, 7, 21)), isFalse);
      expect(step(g, 'u1', sp(2, 7, 22)), LadderGroupStep.resultReported);
      expect(canContest(g, 'u1', sp(2, 7, 22)), isFalse);
    });

    test('contestado, confirmado, W.O. e fechado', () {
      expect(step(testGroup(resultStatus: 'contested'), 'u1', sp(2, 8)),
          LadderGroupStep.contested);
      expect(step(testGroup(resultStatus: 'confirmed'), 'u1', sp(2, 8)),
          LadderGroupStep.confirmed);
      expect(
        step(
          testGroup(walkovers: [
            {'uid': 'u4', 'reason': 'no_proposal'},
          ]),
          'u1',
          sp(2, 8),
        ),
        LadderGroupStep.walkover,
      );
      expect(step(testGroup(status: 'closed'), 'u1', sp(2, 8)),
          LadderGroupStep.closed);
    });
  });

  group('regras das ações', () {
    test('propor data: só com o agendamento aberto e antes do fim da rodada',
        () {
      expect(canProposeDate(testGroup(), 'u1', window, sp(2, 21, 23)), isTrue);
      expect(canProposeDate(testGroup(), 'u1', window, sp(2, 22)), isFalse);
      expect(canProposeDate(testGroup(), 'zz', window, sp(2, 2)), isFalse);
      expect(
        canProposeDate(
            testGroup(resultStatus: 'reported'), 'u1', window, sp(2, 2)),
        isFalse,
      );
    });

    test('unansweredBy ignora as propostas do próprio atleta', () {
      final g = testGroup(proposals: [
        proposal('p1', 'u4', sp(2, 6, 19)),
        proposal('p2', 'u1', sp(2, 7, 19), answers: {'u4': 'no'}),
      ]);
      expect(unansweredBy(g, 'u4'), isEmpty);
      expect(unansweredBy(g, 'u2').map((p) => p.id), ['p1', 'p2']);
      expect(yesCount(g, g.proposals.first), 1);
    });

    test('o texto do passo traz o prazo e quem marca', () {
      final copy = groupStepCopy(
        step: LadderGroupStep.waitProposal,
        group: testGroup(),
        window: window,
      );
      expect(copy.title, 'Aguardando a data');
      expect(copy.detail, contains('Duda marca o jogo'));
      expect(copy.detail, contains('até sex, 05/02'));
    });
  });
}
