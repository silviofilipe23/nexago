import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/raffle/domain/raffle_entry.dart';

import '../support/raffle_fixtures.dart';

void main() {
  group('Raffle.fromMap', () {
    test('lê prêmios, requisitos, indicação e ganhadores', () {
      final raffle = raffleOf(
        status: 'drawn',
        requirements: [
          requirementMap('a1', 'min_tournaments', min: 2),
          requirementMap('d1', 'follow', handle: '@dropshot'),
        ],
        winners: [winnerMap(slot: 0, prizeId: 'p1', uid: testUid)],
      );

      expect(raffle.status, RaffleStatus.drawn);
      expect(raffle.prizes.map((p) => p.id), ['p1', 'p2']);
      expect(raffle.prizeUnits, 3);
      expect(raffle.automaticRequirements.single.min, 2);
      expect(raffle.declaredRequirements.single.handle, '@dropshot');
      expect(raffle.needsInstagram, isTrue);
      expect(raffle.referral.enabled, isTrue);
      expect(raffle.referral.maxBonusTickets, 10);
      expect(raffle.winners.single.uid, testUid);
      expect(raffle.closesAt, DateTime(2026, 12, 20, 23, 59));
    });

    test('campos ausentes ou de tipo errado não quebram', () {
      final raffle = Raffle.fromMap('x', {
        'status': 42,
        'prizes': 'nada',
        'requirements': [
          {'kind': 'follow'}, // sem id: fora
          {'id': 'r1', 'kind': 'kind_novo'},
        ],
        'referral': null,
      });

      expect(raffle.status, RaffleStatus.draft);
      expect(raffle.prizes, isEmpty);
      expect(raffle.requirements.single.kind, RaffleRequirementKind.custom);
      expect(raffle.referral.enabled, isFalse);
      expect(raffle.title, '');
    });

    test('desclassificado não conta como ganhador', () {
      final raffle = raffleOf(
        status: 'drawn',
        winners: [winnerMap(slot: 0, prizeId: 'p1', status: 'disqualified')],
      );
      expect(raffle.winners.single.stands, isFalse);
    });
  });

  group('RaffleRequirementKind', () {
    test('automáticos e declarados conforme o contrato', () {
      final automatic = RaffleRequirementKind.values
          .where((k) => k.automatic)
          .map((k) => k.key);
      expect(automatic, [
        'profile_complete',
        'phone_verified',
        'sport',
        'location',
        'min_tournaments',
        'min_bookings',
        'account_before',
        'gender',
      ]);
      expect(
        RaffleRequirementKind.values
            .where((k) => k.needsInstagram)
            .map((k) => k.key),
        ['follow', 'post_tag', 'comment'],
      );
    });
  });

  group('RaffleEntry e respostas das callables', () {
    test('entrada com declarações e chances', () {
      final entry = entryOf();
      expect(entry.luckyNumber, 427);
      expect(entry.tickets, 3);
      expect(entry.bonusTickets, 2);
      expect(entry.refCode, 'MARI7Q');
      expect(entry.declaredRequirementIds, {'d1'});
    });

    test('getRaffleEligibility: met null é declarado', () {
      final eligibility = RaffleEligibility.fromMap(testUid, {
        'checks': [
          {'requirementId': 'a1', 'met': false, 'progress': '1 de 2 torneios'},
          {'requirementId': 'd1', 'met': null, 'progress': null},
        ],
        'eligible': false,
        'entry': null,
      });

      expect(eligibility.eligible, isFalse);
      expect(eligibility.checkFor('a1')?.met, isFalse);
      expect(eligibility.checkFor('a1')?.progress, '1 de 2 torneios');
      expect(eligibility.checkFor('d1')?.met, isNull);
      expect(eligibility.entry, isNull);
    });

    test('joinRaffle: entrada e alreadyJoined', () {
      final result = JoinRaffleResult.fromMap(testUid, {
        'entry': {'uid': testUid, 'luckyNumber': 7, 'refCode': 'ABC123'},
        'alreadyJoined': true,
      });
      expect(result.alreadyJoined, isTrue);
      expect(result.entry?.luckyNumber, 7);
      expect(result.entry?.tickets, 1);
    });

    test('motivo de recusa desconhecido vira null', () {
      expect(
        RaffleJoinRejection.fromKey('missing_instagram'),
        RaffleJoinRejection.missingInstagram,
      );
      expect(RaffleJoinRejection.fromKey('outro'), isNull);
    });
  });
}
