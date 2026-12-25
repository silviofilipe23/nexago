import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_arena_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_tabs_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_live_stream.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

TournamentMatch _match({
  required String id,
  String status = TournamentMatchStatus.scheduled,
  int matchNumber = 1,
  DateTime? scheduleTime,
  DateTime? matchStartedAt,
  String courtName = '',
  String matchType = 'bracket',
  String poolId = '',
  bool isGroupMatch = false,
  int round = 1,
  String courtId = '',
  String teamAId = 'a',
}) {
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: 'c1',
    round: round,
    matchType: matchType,
    poolId: poolId,
    teamAId: teamAId,
    teamBId: 'b',
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: isGroupMatch,
    matchNumber: matchNumber,
    scheduleTime: scheduleTime,
    matchStartedAt: matchStartedAt,
    courtName: courtName,
    courtId: courtId,
  );
}

final _now = DateTime(2026, 8, 21, 11, 28);

void main() {
  group('upcomingTournamentMatches', () {
    test('devolve as agendadas do dia em ordem cronológica', () {
      final matches = [
        _match(id: 'tarde', scheduleTime: DateTime(2026, 8, 21, 16)),
        _match(id: 'cedo', scheduleTime: DateTime(2026, 8, 21, 12)),
      ];

      final upcoming = upcomingTournamentMatches(
        matches,
        _now,
        tournamentRunningToday: true,
      );

      expect(upcoming.map((m) => m.id), ['cedo', 'tarde']);
    });

    test('partida sem horário entra, no fim, por número do jogo', () {
      // `dayKey` é apagado no desagendamento e a fila do dia é a única âncora
      // que sobra — sumir com ela esconderia justamente quem está esperando.
      final matches = [
        _match(id: 'sem-horario-30', matchNumber: 30),
        _match(id: 'agendada', scheduleTime: DateTime(2026, 8, 21, 16)),
        _match(id: 'sem-horario-20', matchNumber: 20),
      ];

      final upcoming = upcomingTournamentMatches(
        matches,
        _now,
        tournamentRunningToday: true,
      );

      expect(upcoming.map((m) => m.id), [
        'agendada',
        'sem-horario-20',
        'sem-horario-30',
      ]);
    });

    test('não repete o que já está em quadra', () {
      // Ao vivo tem lista própria; aparecer nas duas contaria a partida duas
      // vezes nos chips.
      final matches = [
        _match(
          id: 'ao-vivo',
          status: TournamentMatchStatus.inProgress,
          scheduleTime: DateTime(2026, 8, 21, 11),
        ),
        _match(id: 'a-seguir', scheduleTime: DateTime(2026, 8, 21, 12)),
      ];

      final upcoming = upcomingTournamentMatches(
        matches,
        _now,
        tournamentRunningToday: true,
      );

      expect(upcoming.map((m) => m.id), ['a-seguir']);
    });

    test('encerrada e cancelada ficam de fora', () {
      final matches = [
        _match(
          id: 'encerrada',
          status: TournamentMatchStatus.completed,
          scheduleTime: DateTime(2026, 8, 21, 12),
        ),
        _match(
          id: 'cancelada',
          status: TournamentMatchStatus.canceled,
          scheduleTime: DateTime(2026, 8, 21, 13),
        ),
        _match(id: 'a-seguir', scheduleTime: DateTime(2026, 8, 21, 14)),
      ];

      final upcoming = upcomingTournamentMatches(
        matches,
        _now,
        tournamentRunningToday: true,
      );

      expect(upcoming.map((m) => m.id), ['a-seguir']);
    });

    test('partida marcada para outro dia fica de fora', () {
      // Torneio de 3 dias mostrando o sábado inteiro na terça é ruído puro.
      final matches = [
        _match(id: 'amanha', scheduleTime: DateTime(2026, 8, 22, 9)),
        _match(id: 'hoje', scheduleTime: DateTime(2026, 8, 21, 14)),
      ];

      final upcoming = upcomingTournamentMatches(
        matches,
        _now,
        tournamentRunningToday: true,
      );

      expect(upcoming.map((m) => m.id), ['hoje']);
    });

    test('fora do dia de evento, partida sem horário não entra', () {
      // Sem âncora nenhuma e sem torneio rolando, não dá para afirmar que a
      // partida é de hoje.
      final matches = [_match(id: 'sem-horario')];

      final upcoming = upcomingTournamentMatches(
        matches,
        _now,
        tournamentRunningToday: false,
      );

      expect(upcoming, isEmpty);
    });
  });

  group('focusArenaTitle', () {
    test('conta quadras, no plural certo', () {
      expect(focusArenaTitle(const []), 'Nenhum jogo agora');
      expect(
        focusArenaTitle([_match(id: 'a', courtName: '1')]),
        '1 quadra ao vivo',
      );
      expect(
        focusArenaTitle([
          _match(id: 'a', courtName: '1'),
          _match(id: 'b', courtName: '2'),
        ]),
        '2 quadras ao vivo',
      );
    });

    test('transmissão no ar sem jogo: é a arena que está ao vivo', () {
      expect(focusArenaTitle(const [], streaming: true), 'Arena ao vivo');
      expect(
        focusArenaTitle([_match(id: 'a', courtName: '1')], streaming: true),
        '1 quadra ao vivo',
      );
    });

    test('dois jogos abertos na mesma quadra são uma quadra', () {
      expect(
        focusArenaTitle([
          _match(id: 'a', courtName: '1'),
          _match(id: 'b', courtName: '1'),
        ]),
        '1 quadra ao vivo',
      );
    });

    test('a mesma quadra com e sem id, "1" e "Quadra 1", é uma só', () {
      final byId = _match(id: 'a', courtName: '1', courtId: 'q1');
      final byName = _match(id: 'b', courtName: 'Quadra 1');
      expect(focusArenaTitle([byId, byName]), '1 quadra ao vivo');
      expect(focusArenaTitle([byName, byId]), '1 quadra ao vivo');
      expect(
        focusArenaTitle([byId, byName, _match(id: 'c', courtName: '2')]),
        '2 quadras ao vivo',
      );
    });

    test('jogo sem quadra marcada também está em alguma', () {
      expect(
        focusArenaTitle([_match(id: 'a', courtName: '1'), _match(id: 'b')]),
        '2 quadras ao vivo',
      );
    });
  });

  group('câmera e ordem', () {
    const stream = TournamentLiveStream(videoId: 'x', courtId: 'q2');
    final other = _match(id: 'outro', status: 'In Progress', courtId: 'q1');
    final mine = _match(
      id: 'meu',
      status: 'In Progress',
      courtId: 'q3',
      teamAId: 'eu',
    );
    final onCamera = _match(id: 'cam', status: 'In Progress', courtId: 'q2');

    test('câmera primeiro, depois a do atleta', () {
      final ordered = focusArenaLiveOrder(
        [other, mine, onCamera],
        stream: stream,
        myTeamIds: const {'eu'},
      );
      expect(ordered.map((m) => m.id), ['cam', 'meu', 'outro']);
    });

    test('live do torneio inteiro não aponta para partida nenhuma', () {
      const whole = TournamentLiveStream(videoId: 'x');
      expect(focusArenaIsOnCamera(whole, onCamera), isFalse);
      expect(focusArenaIsOnCamera(null, onCamera), isFalse);
      expect(focusArenaIsOnCamera(stream, onCamera), isTrue);
    });

    test('na quadra da câmera, só o jogo em andamento', () {
      final waiting = _match(id: 'w', courtId: 'q2');
      expect(focusArenaIsOnCamera(stream, waiting), isFalse);
    });
  });

  group('fila', () {
    FocusArenaQueueText text(
      TournamentMatch m, {
      String? a = 'Bia & Lara',
      String? b = 'Nina & Ju',
    }) => focusArenaQueueTextOf(
      m,
      sideA: a,
      sideB: b,
      categoryName: 'Feminino B',
      phase: focusArenaPhaseLabel(m),
    );

    test('grupo: confronto, quadra, jogo, categoria e grupo', () {
      final t = text(
        _match(
          id: 'g',
          courtName: '1',
          matchNumber: 15,
          matchType: 'Group',
          poolId: 'A',
          isGroupMatch: true,
        ),
      );
      expect(t.title, 'Bia & Lara × Nina & Ju');
      expect(t.meta, 'Quadra 1 · Jogo 15 · Feminino B · Grupo A');
    });

    test('sem dupla nenhuma, o título é a categoria', () {
      final t = text(
        _match(id: 'f', matchType: 'Final', matchNumber: 16),
        a: null,
        b: null,
      );
      expect(t.title, 'Feminino B');
      expect(t.meta, 'Quadra a definir · Jogo 16 · Final');
    });

    test('um lado só definido', () {
      final m = _match(id: 'f', matchType: 'Final');
      expect(text(m, a: null).title, 'A definir × Nina & Ju');
      expect(text(m, b: null).title, 'Bia & Lara × a definir');
    });

    test('rodada King of the Court: a fase no título, sem "Jogo N"', () {
      final t = text(
        _match(id: 'k', matchType: 'koc_round', matchNumber: 3, poolId: 'A'),
        a: null,
        b: null,
      );
      expect(t.title, 'Classificatória · Rodada 3');
      expect(t.meta, 'Quadra a definir · Feminino B');
    });

    test('rodada King of the Court do atleta diz que é dele', () {
      final m = _match(id: 'k', matchType: 'koc_round', matchNumber: 3);
      final t = focusArenaQueueTextOf(
        m,
        sideA: null,
        sideB: null,
        categoryName: 'Misto A',
        phase: focusArenaPhaseLabel(m),
        isMine: true,
      );
      expect(t.title, 'Sua rodada');
      expect(t.meta, 'Quadra a definir · Misto A · Classificatória · Rodada 3');
    });
  });

  test('fase do mata-mata sai da contagem de jogos da rodada', () {
    final quarters = [
      for (var i = 0; i < 4; i++)
        _match(id: 'k$i', matchType: 'knockout', round: 2),
    ];
    expect(
      focusArenaPhaseLabel(quarters.first, categoryMatches: quarters),
      'Quartas de final',
    );
  });
}
