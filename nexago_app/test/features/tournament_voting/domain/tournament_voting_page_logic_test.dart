import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting_logic.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting_page_logic.dart';

const _candidates = [
  VotingCandidate(uid: 'r', name: 'Rafael Moura', teamId: 'A'),
  VotingCandidate(uid: 'c', name: 'Caio Brandão', teamId: 'B'),
  VotingCandidate(uid: 'd', name: 'Diego Furtado', teamId: 'C'),
  VotingCandidate(uid: 'me', name: 'Bruno Teles', teamId: 'D'),
  VotingCandidate(uid: 'mate', name: 'André Leal', teamId: 'D'),
];

VotingStandings _st({
  VotingPhase phase = VotingPhase.open,
  List<VotingLeader> leaders = const [],
  int? othersCount,
  int? othersPct,
  List<VotingLeader> winners = const [],
  List<VotingFinalRow> finalRows = const [],
  int? athleteVoters,
  int? athleteTotal,
  int? publicVoters,
}) =>
    VotingStandings(
      tournamentId: 't1',
      categoryId: 'ini-m',
      phase: phase,
      candidates: _candidates,
      candidateCount: _candidates.length,
      leaders: leaders,
      othersCount: othersCount,
      othersPct: othersPct,
      winners: winners,
      finalRows: finalRows,
      athleteVoters: athleteVoters,
      athleteTotal: athleteTotal,
      publicVoters: publicVoters,
    );

void main() {
  group('votingCandidateRows', () {
    final standings = _st(
      leaders: const [
        VotingLeader(uid: 'c', name: 'Caio Brandão', pct: 40),
        VotingLeader(uid: 'r', name: 'Rafael Moura', pct: 30),
      ],
    );

    test('votáveis primeiro por % e nome; você e o parceiro no fim', () {
      final rows = votingCandidateRows(
        standings: standings,
        viewerUid: 'me',
        query: '',
        showPct: true,
      );
      expect(rows.map((r) => r.uid), ['c', 'r', 'd', 'me', 'mate']);
      expect(rows.map((r) => r.state), [
        CandidateRowState.enabled,
        CandidateRowState.enabled,
        CandidateRowState.enabled,
        CandidateRowState.self,
        CandidateRowState.teammate,
      ]);
      expect(rows.first.pct, 40);
      expect(rows[2].pct, isNull);
    });

    test('sem % (reta final) nenhuma linha traz número', () {
      final rows = votingCandidateRows(
        standings: standings,
        viewerUid: 'me',
        query: '',
        showPct: false,
      );
      expect(rows.every((r) => r.pct == null), isTrue);
      expect(rows.map((r) => r.uid).take(3), ['c', 'd', 'r']);
    });

    test('busca ignora acento e caixa', () {
      final rows = votingCandidateRows(
        standings: standings,
        viewerUid: 'me',
        query: 'brandao',
        showPct: true,
      );
      expect(rows.map((r) => r.uid), ['c']);
    });

    test('iniciais', () {
      expect(votingInitials('Rafael Moura'), 'RM');
      expect(votingInitials('Caio'), 'C');
      expect(votingInitials('  '), '?');
    });
  });

  group('votingPreselectedUid', () {
    final standings = _st();

    test('voto em candidato votável fica marcado', () {
      expect(
        votingPreselectedUid(
          standings: standings,
          viewerUid: 'me',
          ballot: const VotingBallot(candidateUid: 'r', weight: 3),
        ),
        'r',
      );
    });

    test('voto em quem virou parceiro ou em si mesmo não marca', () {
      expect(
        votingPreselectedUid(
          standings: standings,
          viewerUid: 'me',
          ballot: const VotingBallot(candidateUid: 'mate', weight: 3),
        ),
        isNull,
      );
      expect(
        votingPreselectedUid(
          standings: standings,
          viewerUid: 'me',
          ballot: const VotingBallot(
            candidateUid: 'me',
            weight: 3,
            pendingPhone: true,
          ),
        ),
        isNull,
      );
    });

    test('voto em quem saiu da categoria não marca', () {
      expect(
        votingPreselectedUid(
          standings: standings,
          viewerUid: 'me',
          ballot: const VotingBallot(candidateUid: 'zz', weight: 1),
        ),
        isNull,
      );
      expect(
        votingPreselectedUid(
          standings: standings,
          viewerUid: 'me',
          ballot: null,
        ),
        isNull,
      );
    });
  });

  group('votingConfirmAction', () {
    test('sem escolha: "Confirmar voto" desabilitado', () {
      final a = votingConfirmAction(
        chosenName: null,
        chosenUid: null,
        currentVoteUid: null,
      );
      expect(a.label, 'Confirmar voto');
      expect(a.enabled, isFalse);
      expect(a.keepsCurrentVote, isFalse);
    });

    test('escolha nova: "Confirmar voto em {nome}"', () {
      final a = votingConfirmAction(
        chosenName: 'Rafael Moura',
        chosenUid: 'r',
        currentVoteUid: null,
      );
      expect(a.label, 'Confirmar voto em Rafael Moura');
      expect(a.enabled, isTrue);
    });

    test('trocar: o voto atual marcado não confirma nada', () {
      final a = votingConfirmAction(
        chosenName: 'Rafael Moura',
        chosenUid: 'r',
        currentVoteUid: 'r',
      );
      expect(a.label, 'Trocar meu voto');
      expect(a.enabled, isFalse);
      expect(a.keepsCurrentVote, isTrue);

      final other = votingConfirmAction(
        chosenName: 'Caio Brandão',
        chosenUid: 'c',
        currentVoteUid: 'r',
      );
      expect(other.label, 'Confirmar voto em Caio Brandão');
      expect(other.enabled, isTrue);
    });
  });

  group('barras', () {
    test('parcial: líderes + "Outros N"', () {
      final rows = votingPartialRows(
        _st(
          leaders: const [VotingLeader(uid: 'r', name: 'Rafael', pct: 35)],
          othersCount: 26,
          othersPct: 20,
        ),
      );
      expect(rows.map((r) => r.name), ['Rafael', 'Outros 26']);
      expect(rows.last.aggregate, isTrue);
      expect(rows.last.pct, 20);
    });

    test('parcial sem "outros" não ganha linha agregada', () {
      final rows = votingPartialRows(
        _st(leaders: const [VotingLeader(uid: 'r', name: 'Rafael', pct: 100)]),
      );
      expect(rows, hasLength(1));
    });

    test('"Como ficou": vencedor em destaque, linha agregada sem uid', () {
      final rows = votingFinalRows(
        _st(
          phase: VotingPhase.announced,
          winners: const [VotingLeader(uid: 'r', name: 'Rafael', pct: 36)],
          finalRows: const [
            VotingFinalRow(uid: 'r', name: 'Rafael', pct: 36),
            VotingFinalRow(uid: 'c', name: 'Caio', pct: 27),
            VotingFinalRow(uid: '', name: 'Outros 29', pct: 37),
          ],
        ),
      );
      expect(rows.map((r) => r.highlight), [true, false, false]);
      expect(rows.map((r) => r.aggregate), [false, false, true]);
    });
  });

  group('votingDecidedText', () {
    test('plural e termina com "A votação fechou."', () {
      expect(
        votingDecidedText(
          _st(
            phase: VotingPhase.announced,
            athleteVoters: 27,
            athleteTotal: 32,
            publicVoters: 86,
          ),
        ),
        'Votaram 27 dos 32 atletas da categoria (cada voto vale 3) e 86 '
        'pessoas do público (cada voto vale 1). A votação fechou.',
      );
    });

    test('singular', () {
      expect(
        votingDecidedText(
          _st(
            phase: VotingPhase.announced,
            athleteVoters: 1,
            athleteTotal: 8,
            publicVoters: 1,
          ),
        ),
        'Votou 1 dos 8 atletas da categoria (cada voto vale 3) e 1 pessoa '
        'do público (cada voto vale 1). A votação fechou.',
      );
    });

    test('sem os números: vazio', () {
      expect(votingDecidedText(_st(phase: VotingPhase.announced)), '');
    });
  });

  test('link de compartilhar do portal do atleta', () {
    expect(
      votingShareUri('t1', 'ini-m').toString(),
      'https://atleta.nexago.com.br/votacao/t1/ini-m',
    );
  });

  test('primeiro nome', () {
    expect(votingFirstName('  Rafael  Moura '), 'Rafael');
    expect(votingFirstName(''), '');
  });

  test('nome do candidato pelo uid', () {
    expect(votingCandidateName(_st(), 'r'), 'Rafael Moura');
    expect(votingCandidateName(_st(), 'zz'), isNull);
  });

  group('votingLocalBallotSettled', () {
    const r = VotingBallot(candidateUid: 'r', weight: 3);
    const rPending =
        VotingBallot(candidateUid: 'r', weight: 1, pendingPhone: true);
    const c = VotingBallot(candidateUid: 'c', weight: 3);

    bool settled(
            VotingBallot? remote, VotingBallot local, VotingBallot? before) =>
        votingLocalBallotSettled(
          local: local,
          remote: remote,
          remoteBeforeCast: before,
        );

    test('o servidor trouxe o mesmo voto: vale o servidor', () {
      expect(settled(r, r, null), isTrue);
    });

    test('promovido em outro lugar (local pendente, servidor contado)', () {
      expect(settled(r, rPending, null), isTrue);
    });

    test('servidor ainda pendente com o local contado: eco velho, fica o local',
        () {
      expect(settled(rPending, r, rPending), isFalse);
    });

    test('trocado em outro aparelho (diferente do que havia antes do voto)',
        () {
      expect(settled(c, r, null), isTrue);
    });

    test('o mesmo de antes do voto voltando: eco velho, fica o local', () {
      expect(settled(c, r, c), isFalse);
    });

    test('sem voto no servidor: fica o local', () {
      expect(settled(null, r, null), isFalse);
    });
  });

  test('votingCandidate acha o candidato pelo uid e ignora uid fora da lista',
      () {
    const standings = VotingStandings(
      tournamentId: 't',
      categoryId: 'c',
      phase: VotingPhase.open,
      candidates: [
        VotingCandidate(uid: 'r', name: 'Rafael Moura', photoUrl: 'https://f'),
      ],
    );

    expect(votingCandidate(standings, 'r')?.photoUrl, 'https://f');
    expect(votingCandidate(standings, 'x'), isNull);
    expect(votingCandidate(standings, null), isNull);
  });
}
