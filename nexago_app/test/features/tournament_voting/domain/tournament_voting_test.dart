import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';

void main() {
  group('VotingPhase.parse', () {
    test('mapeia final_stretch e desconhecido', () {
      expect(VotingPhase.parse('final_stretch'), VotingPhase.finalStretch);
      expect(VotingPhase.parse('open'), VotingPhase.open);
      expect(VotingPhase.parse('announced'), VotingPhase.announced);
      expect(VotingPhase.parse('???'), VotingPhase.waiting);
      expect(VotingPhase.parse(null), VotingPhase.waiting);
    });
  });

  group('VotingConfig.fromMap', () {
    test('doc completo', () {
      final c = VotingConfig.fromMap({
        'enabled': true,
        'awardName': 'Melhor jogador da competição',
        'categories': {
          'cat1': {
            'enabled': true,
            'prizeText': 'Troféu',
            'customAwardName': ' Craque ',
          },
          'cat2': {'enabled': false, 'prizeText': '', 'customAwardName': null},
          'ruim': 'x',
        },
      });
      expect(c.enabled, isTrue);
      expect(c.awardName, 'Melhor jogador da competição');
      expect(c.categories.keys, ['cat1', 'cat2']);
      expect(c.categories['cat1']!.customAwardName, 'Craque');
      expect(c.categories['cat2']!.enabled, isFalse);
      expect(c.categories['cat2']!.customAwardName, isNull);
    });

    test('campos ausentes', () {
      final c = VotingConfig.fromMap({});
      expect(c.enabled, isFalse);
      expect(c.awardName, '');
      expect(c.categories, isEmpty);
    });
  });

  group('VotingStandings.fromMap', () {
    test('fase open completa', () {
      final opened = DateTime(2026, 12, 1);
      final s = VotingStandings.fromMap({
        'tournamentId': 't1',
        'categoryId': 'c1',
        'phase': 'open',
        'awardLabel': 'Destaque',
        'prizeText': 'Troféu',
        'candidateCount': 2,
        'voterCount': 12,
        'candidates': [
          {
            'uid': 'a',
            'teamId': 'tm1',
            'name': 'Ana',
            'photoUrl': 'http://x/a.jpg',
            'teamLabel': 'Ana / Bia',
          },
          {'uid': 'b', 'teamId': 'tm1', 'name': 'Bia', 'photoUrl': null},
        ],
        'leaders': [
          {
            'uid': 'a',
            'name': 'Ana',
            'photoUrl': null,
            'teamLabel': 'Ana / Bia',
            'pct': 60,
          },
        ],
        'othersCount': 1,
        'othersPct': 40,
        'openedAt': opened,
      });
      expect(s.phase, VotingPhase.open);
      expect(s.candidates, hasLength(2));
      expect(s.candidates.first.photoUrl, 'http://x/a.jpg');
      expect(s.candidates.last.photoUrl, isNull);
      expect(s.candidates.last.teamLabel, '');
      expect(s.voterCount, 12);
      expect(s.leaders.single.pct, 60);
      expect(s.othersCount, 1);
      expect(s.othersPct, 40);
      expect(s.openedAt, opened);
      expect(s.closedAt, isNull);
      expect(s.winners, isEmpty);
    });

    test('announced com linha agregada e prêmio dividido', () {
      final s = VotingStandings.fromMap({
        'tournamentId': 't1',
        'categoryId': 'c1',
        'phase': 'announced',
        'winners': [
          {'uid': 'a', 'name': 'Ana', 'pct': 40},
          {'uid': 'b', 'name': 'Bia', 'pct': 40},
        ],
        'sharedPrize': true,
        'finalRows': [
          {'uid': 'a', 'name': 'Ana', 'pct': 40},
          {'uid': '', 'name': 'Outros 3', 'pct': 20},
        ],
        'athleteVoters': 5,
        'athleteTotal': 8,
        'publicVoters': 9,
        'announcedAt': DateTime(2026, 12, 20),
      });
      expect(s.phase, VotingPhase.announced);
      expect(s.sharedPrize, isTrue);
      expect(s.winners.map((w) => w.uid), ['a', 'b']);
      expect(s.finalRows.last.isAggregate, isTrue);
      expect(s.finalRows.first.isAggregate, isFalse);
      expect(s.athleteVoters, 5);
      expect(s.athleteTotal, 8);
      expect(s.publicVoters, 9);
      expect(s.voterCount, isNull);
      expect(s.announcedAt, DateTime(2026, 12, 20));
    });

    test('doc mínimo cancelled e tipos errados', () {
      final s = VotingStandings.fromMap({
        'phase': 'cancelled',
        'candidates': 'x',
        'leaders': [1, 'a'],
        'voterCount': 'many',
        'candidateCount': 'n',
      });
      expect(s.phase, VotingPhase.cancelled);
      expect(s.candidates, isEmpty);
      expect(s.leaders, isEmpty);
      expect(s.voterCount, isNull);
      expect(s.candidateCount, 0);
      expect(s.sharedPrize, isFalse);
    });
  });

  group('VotingBallot.fromMap', () {
    test('contado e pendente', () {
      final a = VotingBallot.fromMap({'candidateUid': 'a', 'weight': 3});
      expect(a!.candidateUid, 'a');
      expect(a.weight, 3);
      expect(a.pendingPhone, isFalse);
      final b = VotingBallot.fromMap({
        'candidateUid': 'a',
        'weight': 1,
        'pendingPhone': true,
      });
      expect(b!.pendingPhone, isTrue);
    });

    test('sem candidato = null; peso estranho = 1', () {
      expect(VotingBallot.fromMap({}), isNull);
      expect(VotingBallot.fromMap({'candidateUid': ''}), isNull);
      expect(
          VotingBallot.fromMap({'candidateUid': 'a', 'weight': 7})!.weight, 1);
    });
  });

  group('VotingAward.fromMap', () {
    test('doc completo e ausentes', () {
      final a = VotingAward.fromMap('t_c_u', {
        'uid': 'u',
        'tournamentId': 't',
        'tournamentName': 'Open',
        'categoryId': 'c',
        'categoryName': 'Mista',
        'awardLabel': 'Destaque',
        'prizeText': 'Troféu',
        'sharedPrize': true,
        'sportCode': 'BT',
        'year': 2026,
        'announcedAt': DateTime(2026, 12, 20),
      });
      expect(a.id, 't_c_u');
      expect(a.tournamentName, 'Open');
      expect(a.sharedPrize, isTrue);
      expect(a.year, 2026);
      expect(a.announcedAt, DateTime(2026, 12, 20));
      final e = VotingAward.fromMap('x', {});
      expect(e.year, isNull);
      expect(e.announcedAt, isNull);
      expect(e.sharedPrize, isFalse);
    });
  });

  group('CastVoteResult.fromMap', () {
    test('counted / pending_phone / lixo', () {
      expect(CastVoteResult.fromMap({'status': 'counted', 'weight': 3}).status,
          CastVoteStatus.counted);
      expect(
          CastVoteResult.fromMap({'status': 'counted', 'weight': 3}).weight, 3);
      expect(
          CastVoteResult.fromMap({'status': 'pending_phone', 'weight': 1})
              .status,
          CastVoteStatus.pendingPhone);
      expect(CastVoteResult.fromMap(null).status, CastVoteStatus.counted);
      expect(CastVoteResult.fromMap(null).weight, 1);
    });
  });
}
