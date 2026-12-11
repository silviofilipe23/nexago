import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_logic.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';

import 'friendly_match_fixtures.dart';

void main() {
  final now = DateTime.utc(2026, 7, 10, 12);
  final gameTime = now.add(const Duration(hours: 48));
  final later = now.add(const Duration(hours: 12));
  final earlier = now.subtract(const Duration(hours: 1));

  /// 1:1 confirmado entre `a` (organizadora) e `b`.
  FriendlyMatch confirmed({Map<String, DateTime> checkIns = const {}}) =>
      testMatch(
        status: FriendlyMatchStatus.confirmed,
        scheduledAt: gameTime,
        slots: [testSlot('b', 'Bia', status: FriendlySlotStatus.accepted)],
        checkInOpenAt: gameTime.subtract(const Duration(minutes: 30)),
        checkInCloseAt: gameTime.add(const Duration(hours: 24)),
        checkIns: checkIns,
      );

  /// Dupla contra dupla: `a` organiza, `b` aceitou, `c` convidado, `d` recusou.
  FriendlyMatch groupMatch({DateTime? cExpiresAt}) => testMatch(
        scheduledAt: gameTime,
        slots: [
          testSlot('b', 'Bia', status: FriendlySlotStatus.accepted),
          testSlot('c', 'Cris', index: 1, expiresAt: cExpiresAt ?? later),
          testSlot('d', 'Duda', index: 2, status: FriendlySlotStatus.declined),
        ],
      );

  group('isClientExpired', () {
    test('vaga pendente vencida expira para o convidado e o organizador 1:1',
        () {
      final m = testMatch(slots: [testSlot('b', 'Bia', expiresAt: earlier)]);
      expect(isClientExpired(m, 'b', now), isTrue);
      expect(isClientExpired(m, 'a', now), isTrue);
    });

    test('dentro do prazo, jogo fechado ou vaga de outro não expira', () {
      final valid = testMatch(slots: [testSlot('b', 'Bia', expiresAt: later)]);
      expect(isClientExpired(valid, 'b', now), isFalse);
      expect(isClientExpired(confirmed(), 'b', now), isFalse);
      // No grupo, a vaga vencida de `c` não "expira" o jogo de `b`.
      expect(
          isClientExpired(groupMatch(cExpiresAt: earlier), 'b', now), isFalse);
      expect(
          isClientExpired(groupMatch(cExpiresAt: earlier), 'c', now), isTrue);
    });
  });

  group('checkInWindowState', () {
    test('antes, dentro e depois da janela', () {
      final m = confirmed();
      expect(
        checkInWindowState(
            m, m.checkInOpenAt!.subtract(const Duration(minutes: 1))),
        FriendlyMatchCheckInWindow.notOpen,
      );
      expect(checkInWindowState(m, gameTime), FriendlyMatchCheckInWindow.open);
      expect(
        checkInWindowState(
            m, m.checkInCloseAt!.add(const Duration(minutes: 1))),
        FriendlyMatchCheckInWindow.closed,
      );
    });
  });

  group('cancellationIsPenalized', () {
    const config = FriendlyMatchConfig.defaults;

    test('com mais de 6h de antecedência não penaliza; dentro penaliza', () {
      final m = confirmed();
      expect(
        cancellationIsPenalized(
            m, config, gameTime.subtract(const Duration(hours: 7))),
        isFalse,
      );
      expect(
        cancellationIsPenalized(
            m, config, gameTime.subtract(const Duration(hours: 5))),
        isTrue,
      );
    });
  });

  group('nextActionFor — montando o grupo', () {
    test('1:1: convidado responde, organizador aguarda', () {
      final m = testMatch(slots: [testSlot('b', 'Bia', expiresAt: later)]);
      expect(nextActionFor('b', m, now), FriendlyMatchNextAction.respond);
      expect(
          nextActionFor('a', m, now), FriendlyMatchNextAction.waitingResponse);
    });

    test('contraproposta: organizador responde, convidado aguarda', () {
      final m = testMatch(slots: [
        testSlot(
          'b',
          'Bia',
          status: FriendlySlotStatus.countered,
          expiresAt: later,
          counterProposal: FriendlyMatchCounterProposal(
            scheduledAt: gameTime,
            proposedByUid: 'b',
          ),
        ),
      ]);
      expect(nextActionFor('a', m, now), FriendlyMatchNextAction.respond);
      expect(
          nextActionFor('b', m, now), FriendlyMatchNextAction.waitingResponse);
    });

    test('1:1 vencido: convidado vê expirado, organizador repõe a vaga', () {
      final m = testMatch(slots: [testSlot('b', 'Bia', expiresAt: earlier)]);
      expect(nextActionFor('b', m, now), FriendlyMatchNextAction.expired);
      expect(nextActionFor('a', m, now), FriendlyMatchNextAction.fillOpenSlot);
    });

    test('grupo: cada papel tem sua ação', () {
      final m = groupMatch();
      expect(nextActionFor('a', m, now), FriendlyMatchNextAction.fillOpenSlot);
      expect(
          nextActionFor('b', m, now), FriendlyMatchNextAction.waitingResponse);
      expect(nextActionFor('c', m, now), FriendlyMatchNextAction.respond);
      expect(nextActionFor('d', m, now), FriendlyMatchNextAction.finished);
    });

    test('grupo sem vaga aberta: organizador só aguarda', () {
      final m = testMatch(slots: [
        testSlot('b', 'Bia', status: FriendlySlotStatus.accepted),
        testSlot('c', 'Cris', index: 1, expiresAt: later),
      ]);
      expect(
          nextActionFor('a', m, now), FriendlyMatchNextAction.waitingResponse);
    });
  });

  group('nextActionFor — depois de confirmado', () {
    test('aguarda janela, faz check-in, aguarda os outros', () {
      expect(
        nextActionFor('a', confirmed(), now),
        FriendlyMatchNextAction.waitingCheckInWindow,
      );
      expect(
        nextActionFor('a', confirmed(), gameTime),
        FriendlyMatchNextAction.checkInAvailable,
      );
      final checked = confirmed(checkIns: {'a': gameTime});
      expect(
        nextActionFor('a', checked, gameTime),
        FriendlyMatchNextAction.checkInWaitingOther,
      );
      expect(
        nextActionFor('b', checked, gameTime),
        FriendlyMatchNextAction.checkInAvailable,
      );
    });

    test('realizado: avalia cada pessoa até revelar ou enviar nesta sessão',
        () {
      final m = testMatch(
        status: FriendlyMatchStatus.completed,
        participantUids: const ['a', 'b', 'c'],
        reviews: const {
          'a': {'b': FriendlyMatchReview(stars: 5)},
          'b': {'a': FriendlyMatchReview(stars: 5)},
        },
      );
      expect(pendingReviewTargets(m, 'a'), ['c']);
      expect(nextActionFor('a', m, now), FriendlyMatchNextAction.review);
      expect(
        nextActionFor('a', m, now, submittedReviewees: {'c'}),
        FriendlyMatchNextAction.reviewWaitingOther,
      );
      expect(pendingReviewTargets(m, 'c'), ['a', 'b']);
    });

    test('estados terminais não pedem ação', () {
      for (final status in [
        FriendlyMatchStatus.cancelled,
        FriendlyMatchStatus.noShow,
        FriendlyMatchStatus.unfilled,
        FriendlyMatchStatus.reviewed,
      ]) {
        expect(
          nextActionFor('a', testMatch(status: status), now),
          FriendlyMatchNextAction.finished,
        );
      }
    });
  });

  group('rótulos', () {
    test('vagas faltando e feedback do aceite', () {
      final m = groupMatch();
      expect(friendlyMatchMissingSlotsLabel(m), 'Faltam 2 vagas');
      expect(
        friendlyMatchAcceptSuccessMessage(m),
        'Presença confirmada! Falta 1 vaga para fechar o jogo.',
      );
      final last = testMatch(slots: [testSlot('b', 'Bia')]);
      expect(friendlyMatchMissingSlotsLabel(last), 'Falta 1 vaga');
      expect(friendlyMatchAcceptSuccessMessage(last),
          'Deu match! Jogo confirmado 🎉');
    });

    test('sugestão de convidados por esporte', () {
      expect(
          suggestedInviteeCount('VOLEI_PRAIA', FriendlyMatchObjective.friendly),
          3);
      expect(
          suggestedInviteeCount(
              'beach_tennis', FriendlyMatchObjective.training),
          3);
      expect(
          suggestedInviteeCount('VOLEI_PRAIA', FriendlyMatchObjective.partner),
          1);
      expect(
          suggestedInviteeCount('CORRIDA', FriendlyMatchObjective.friendly), 1);
    });

    test('compatibilityLabel formata o score congelado; nulo fica nulo', () {
      expect(compatibilityLabel(94), '94% compatível');
      expect(compatibilityLabel(null), isNull);
    });
  });
}
