import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_sequence_logic.dart';

TournamentMatch _match(
  String id, {
  int matchNumber = 0,
  String status = 'Scheduled',
  DateTime? scheduleTime,
  DateTime? matchStartedAt,
  DateTime? matchEndedAt,
  String queueStatus = '',
}) {
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: 'cat',
    round: 1,
    matchType: 'pool',
    poolId: 'p1',
    teamAId: 'a$id',
    teamBId: 'b$id',
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: true,
    matchNumber: matchNumber,
    scheduleTime: scheduleTime,
    matchStartedAt: matchStartedAt,
    matchEndedAt: matchEndedAt,
    queueStatus: queueStatus,
  );
}

DateTime _at(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 11, 30, hour, minute);

List<String> _ids(List<TournamentMatch> matches) =>
    [for (final m in matches) m.id];

void main() {
  group('compareMatchSequence', () {
    test('ordena pelo horário agendado', () {
      final ordered = [
        _match('c', matchNumber: 1, scheduleTime: _at(11)),
        _match('a', matchNumber: 3, scheduleTime: _at(9)),
        _match('b', matchNumber: 2, scheduleTime: _at(10)),
      ]..sort(compareMatchSequence);

      expect(_ids(ordered), ['a', 'b', 'c']);
    });

    test('empata no horário pelo número do jogo', () {
      final ordered = [
        _match('j2', matchNumber: 2, scheduleTime: _at(9)),
        _match('j1', matchNumber: 1, scheduleTime: _at(9)),
      ]..sort(compareMatchSequence);

      expect(_ids(ordered), ['j1', 'j2']);
    });

    test('encerrada sem horário fica no lugar pelo início ou fim real', () {
      final ordered = [
        _match('depois', scheduleTime: _at(11)),
        _match('fim', status: 'Completed', matchEndedAt: _at(10, 30)),
        _match('inicio', status: 'Completed', matchStartedAt: _at(9)),
      ]..sort(compareMatchSequence);

      expect(_ids(ordered), ['inicio', 'fim', 'depois']);
    });

    test('sem âncora de tempo vai para o fim, pelo número do jogo', () {
      final ordered = [
        _match('sem2', matchNumber: 2),
        _match('com', matchNumber: 9, scheduleTime: _at(9)),
        _match('sem1', matchNumber: 1),
      ]..sort(compareMatchSequence);

      expect(_ids(ordered), ['com', 'sem1', 'sem2']);
    });
  });

  group('currentMatchSequenceIndex', () {
    test('aponta a primeira partida em quadra', () {
      final ordered = [
        _match('1', status: 'Completed'),
        _match('2', status: 'In Progress'),
        _match('3', status: 'In Progress'),
        _match('4'),
      ];

      expect(currentMatchSequenceIndex(ordered), 1);
    });

    test('em quadra ganha de jogo antigo esquecido em aberto', () {
      final ordered = [
        _match('esquecido'),
        _match('2', status: 'Completed'),
        _match('ao-vivo', status: 'In Progress'),
      ];

      expect(currentMatchSequenceIndex(ordered), 2);
    });

    test('chamada para a quadra conta como ponto atual', () {
      final ordered = [
        _match('esquecido'),
        _match('chamada', queueStatus: 'on_court'),
      ];

      expect(currentMatchSequenceIndex(ordered), 1);
    });

    test('chamada que já terminou não conta como em quadra', () {
      final ordered = [
        _match('1', status: 'Completed', queueStatus: 'on_court'),
        _match('2'),
      ];

      expect(currentMatchSequenceIndex(ordered), 1);
    });

    test('sem nada em quadra, a primeira ainda por jogar', () {
      final ordered = [
        _match('1', status: 'Completed'),
        _match('2', status: 'Canceled'),
        _match('3'),
        _match('4'),
      ];

      expect(currentMatchSequenceIndex(ordered), 2);
    });

    test('tudo encerrado não tem ponto atual', () {
      final ordered = [
        _match('1', status: 'Completed'),
        _match('2', status: 'Canceled'),
      ];

      expect(currentMatchSequenceIndex(ordered), isNull);
    });

    test('lista vazia não tem ponto atual', () {
      expect(currentMatchSequenceIndex(const []), isNull);
    });
  });
}
