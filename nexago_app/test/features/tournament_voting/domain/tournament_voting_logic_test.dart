import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting_logic.dart';

VotingCandidate cand(String uid, {String teamId = ''}) =>
    VotingCandidate(uid: uid, teamId: teamId, name: uid, teamLabel: '');

VotingStandings standings(
  VotingPhase phase, {
  List<VotingCandidate> candidates = const [],
}) =>
    VotingStandings(
      tournamentId: 't',
      categoryId: 'c',
      phase: phase,
      candidates: candidates,
    );

VotingBallot ballot(String uid, {bool pending = false}) =>
    VotingBallot(candidateUid: uid, weight: 1, pendingPhone: pending);

void main() {
  final cands = [cand('a'), cand('b')];

  group('votingScreenState', () {
    test('sem standings, waiting e cancelled = unavailable', () {
      expect(votingScreenState(standings: null, myBallot: null),
          VotingScreenState.unavailable);
      for (final p in [VotingPhase.waiting, VotingPhase.cancelled]) {
        expect(votingScreenState(standings: standings(p), myBallot: null),
            VotingScreenState.unavailable);
      }
    });

    test('announced = result; closed = closedWaiting', () {
      expect(
          votingScreenState(
              standings: standings(VotingPhase.announced), myBallot: null),
          VotingScreenState.result);
      expect(
          votingScreenState(
              standings: standings(VotingPhase.closed), myBallot: ballot('a')),
          VotingScreenState.closedWaiting);
    });

    test('open: sem voto = choose, voto contado válido = voted', () {
      final s = standings(VotingPhase.open, candidates: cands);
      expect(votingScreenState(standings: s, myBallot: null),
          VotingScreenState.choose);
      expect(votingScreenState(standings: s, myBallot: ballot('a')),
          VotingScreenState.voted);
    });

    test('open: voto em quem saiu da categoria = choose', () {
      final s = standings(VotingPhase.open, candidates: cands);
      expect(votingScreenState(standings: s, myBallot: ballot('zzz')),
          VotingScreenState.choose);
    });

    test('pendente em candidato válido = pendingPhone (open e final_stretch)',
        () {
      for (final p in [VotingPhase.open, VotingPhase.finalStretch]) {
        final s = standings(p, candidates: cands);
        expect(
            votingScreenState(
                standings: s, myBallot: ballot('a', pending: true)),
            VotingScreenState.pendingPhone);
      }
    });

    test('pendente em quem saiu = choose (open)', () {
      final s = standings(VotingPhase.open, candidates: cands);
      expect(
          votingScreenState(
              standings: s, myBallot: ballot('zzz', pending: true)),
          VotingScreenState.choose);
    });

    test('final_stretch sempre finalStretch (com ou sem voto)', () {
      final s = standings(VotingPhase.finalStretch, candidates: cands);
      expect(votingScreenState(standings: s, myBallot: null),
          VotingScreenState.finalStretch);
      expect(votingScreenState(standings: s, myBallot: ballot('a')),
          VotingScreenState.finalStretch);
      expect(votingScreenState(standings: s, myBallot: ballot('zzz')),
          VotingScreenState.finalStretch);
    });
  });

  group('candidateRowState', () {
    final all = [
      cand('me', teamId: 'T1'),
      cand('mate', teamId: 'T1'),
      cand('other', teamId: 'T2'),
      cand('loose'),
    ];
    CandidateRowState of(String uid, {String viewer = 'me'}) =>
        candidateRowState(
          viewerUid: viewer,
          candidate: all.firstWhere((c) => c.uid == uid),
          all: all,
        );

    test('self, teammate, enabled', () {
      expect(of('me'), CandidateRowState.self);
      expect(of('mate'), CandidateRowState.teammate);
      expect(of('other'), CandidateRowState.enabled);
    });

    test('espectador que não é candidato vê tudo habilitado', () {
      expect(of('mate', viewer: 'fan'), CandidateRowState.enabled);
    });

    test('teamId vazio não vira colega', () {
      final a = [cand('me'), cand('loose')];
      expect(candidateRowState(viewerUid: 'me', candidate: a[1], all: a),
          CandidateRowState.enabled);
    });
  });

  group('votingErrorText', () {
    test('os cinco reasons + voting_disabled', () {
      expect(votingErrorText('voting_closed'), 'A votação já fechou.');
      expect(votingErrorText('self_vote'), 'Não dá para votar em si mesmo.');
      expect(
          votingErrorText('teammate_vote'), 'Não dá para votar no parceiro.');
      expect(votingErrorText('phone_taken'),
          'Este celular já votou nesta categoria.');
      expect(votingErrorText('not_candidate'),
          'Esse atleta não está mais na categoria.');
      expect(votingErrorText('voting_disabled'),
          'Esta votação não está disponível.');
    });

    test('desconhecido e nulo = genérico', () {
      expect(votingErrorText('xpto'), votingGenericErrorText);
      expect(votingErrorText(null), votingGenericErrorText);
    });
  });

  group('votingErrorReason', () {
    test('lê details.reason da FirebaseFunctionsException', () {
      final e = FirebaseFunctionsException(
        message: 'x',
        code: 'failed-precondition',
        details: {'reason': 'self_vote'},
      );
      expect(votingErrorReason(e), 'self_vote');
    });

    test('details ausente, string ou outro erro = null', () {
      expect(
          votingErrorReason(
              FirebaseFunctionsException(message: 'x', code: 'internal')),
          isNull);
      expect(
          votingErrorReason(FirebaseFunctionsException(
              message: 'x', code: 'internal', details: 'oi')),
          isNull);
      expect(votingErrorReason(StateError('x')), isNull);
    });
  });
}
