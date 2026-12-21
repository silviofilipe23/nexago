import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_actions.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting_repository.dart';

const _key = (tournamentId: 't1', categoryId: 'ini-m');

class _FakeService implements TournamentVotingService {
  _FakeService(this.results);

  /// Um item por chamada: [CastVoteResult] ou erro a lançar.
  final List<Object> results;
  final calls = <String>[];

  @override
  Future<CastVoteResult> castVote({
    required String tournamentId,
    required String categoryId,
    required String candidateUid,
  }) async {
    calls.add('$tournamentId/$categoryId/$candidateUid');
    final next = results.removeAt(0);
    if (next is CastVoteResult) return next;
    throw next;
  }
}

const _counted3 = CastVoteResult(status: CastVoteStatus.counted, weight: 3);
const _pending = CastVoteResult(status: CastVoteStatus.pendingPhone, weight: 1);
const _counted1 = CastVoteResult(status: CastVoteStatus.counted, weight: 1);

void main() {
  group('castVoteWithPhone', () {
    test('voto contado não abre o celular', () async {
      final service = _FakeService([_counted3]);
      var asked = 0;
      final outcome = await castVoteWithPhone(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async {
          asked++;
          return '+5562981234567';
        },
      );
      expect(outcome, isA<VoteCounted>());
      expect((outcome as VoteCounted).weight, 3);
      expect(asked, 0);
      expect(service.calls, ['t1/ini-m/r']);
    });

    test('pendente + celular confirmado vota de novo no mesmo, uma vez',
        () async {
      final service = _FakeService([_pending, _counted1]);
      final outcome = await castVoteWithPhone(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async => '+5562981234567',
      );
      expect(outcome, isA<VoteCounted>());
      expect(service.calls, ['t1/ini-m/r', 't1/ini-m/r']);
    });

    test('pendente de novo depois do celular não entra em laço', () async {
      final service = _FakeService([_pending, _pending]);
      var asked = 0;
      final outcome = await castVoteWithPhone(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async {
          asked++;
          return '+5562981234567';
        },
      );
      expect(outcome, isA<VotePendingPhone>());
      expect((outcome as VotePendingPhone).notice, votingPhoneRetryText);
      expect(asked, 1);
      expect(service.calls, hasLength(2));
    });

    test('sheet fechado sem celular: voto guardado, sem 2ª chamada', () async {
      final service = _FakeService([_pending]);
      final outcome = await castVoteWithPhone(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async => null,
      );
      expect(outcome, isA<VotePendingPhone>());
      expect((outcome as VotePendingPhone).notice, isNull);
      expect(service.calls, hasLength(1));
    });

    test('erro com reason vira o texto da votação', () async {
      final service = _FakeService([
        FirebaseFunctionsException(
          message: 'x',
          code: 'failed-precondition',
          details: const {'reason': 'teammate_vote'},
        ),
      ]);
      final outcome = await castVoteWithPhone(
        service: service,
        key: _key,
        candidateUid: 'mate',
        confirmPhone: () async => null,
      );
      expect(outcome, isA<VoteFailed>());
      expect(
        (outcome as VoteFailed).message,
        'Não dá para votar no parceiro.',
      );
    });

    test('erro na 2ª chamada mantém o voto guardado, com o aviso', () async {
      final service = _FakeService([
        _pending,
        FirebaseFunctionsException(
          message: 'x',
          code: 'failed-precondition',
          details: const {'reason': 'phone_taken'},
        ),
      ]);
      final outcome = await castVoteWithPhone(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async => '+5562981234567',
      );
      expect(outcome, isA<VotePendingPhone>());
      expect(
        (outcome as VotePendingPhone).notice,
        'Este celular já votou nesta categoria.',
      );
    });
  });

  group('confirmPhoneAndRevote (A5)', () {
    test('celular já confirmado em outro lugar: conta sem abrir o SMS',
        () async {
      final service = _FakeService([_counted1]);
      var asked = 0;
      final outcome = await confirmPhoneAndRevote(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async {
          asked++;
          return '+5562981234567';
        },
      );
      expect(outcome, isA<VoteCounted>());
      expect(asked, 0);
      expect(service.calls, ['t1/ini-m/r']);
    });

    test('ainda pendente: abre o SMS e, sem celular, não chama de novo',
        () async {
      final service = _FakeService([_pending]);
      var asked = 0;
      final outcome = await confirmPhoneAndRevote(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async {
          asked++;
          return null;
        },
      );
      expect(outcome, isA<VotePendingPhone>());
      expect((outcome as VotePendingPhone).notice, isNull);
      expect(asked, 1);
      expect(service.calls, ['t1/ini-m/r']);
    });

    test('ainda pendente: com celular vota de novo no mesmo candidato',
        () async {
      final service = _FakeService([_pending, _counted1]);
      final outcome = await confirmPhoneAndRevote(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async => '+5562981234567',
      );
      expect(outcome, isA<VoteCounted>());
      expect(service.calls, ['t1/ini-m/r', 't1/ini-m/r']);
    });

    test('erro na tentativa direta: voto segue guardado, com o aviso, sem SMS',
        () async {
      final service = _FakeService([
        FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'x',
          details: const {'reason': 'phone_taken'},
        ),
      ]);
      var asked = 0;
      final outcome = await confirmPhoneAndRevote(
        service: service,
        key: _key,
        candidateUid: 'r',
        confirmPhone: () async {
          asked++;
          return '+5562981234567';
        },
      );
      expect(outcome, isA<VotePendingPhone>());
      expect(
        (outcome as VotePendingPhone).notice,
        'Este celular já votou nesta categoria.',
      );
      expect(asked, 0);
    });
  });

  group('votingErrorMessage', () {
    test('sem reason: frase amigável, nunca o erro cru', () {
      final message = votingErrorMessage(
        FirebaseFunctionsException(message: 'INTERNAL boom', code: 'internal'),
      );
      expect(message, startsWith('Não foi possível registrar o voto.'));
      expect(message, isNot(contains('boom')));
    });
  });
}
