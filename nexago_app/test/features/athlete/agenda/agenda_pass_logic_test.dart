import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_card_context.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pass_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pendencies.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import 'agenda_pass_test_support.dart';

final _now = agendaPassTestNow;

DateTime _jan(int day, [int hour = 0, int minute = 0]) =>
    DateTime(2027, 1, day, hour, minute);

/// Item sem fábrica no apoio: sem fim, com aula completa, status fora do
/// comum, desafio.
AthleteAgendaItem _item(
  AthleteAgendaItemKind kind,
  DateTime start, {
  String id = 'x',
  DateTime? end,
  String status = 'CONFIRMADO',
  AthleteAgendaRentalPayload? rental,
  AthleteAgendaClassPayload? klass,
  AthleteAgendaClubSessionPayload? club,
  AthleteAgendaFriendlyMatchPayload? friendly,
  AthleteAgendaTournamentPayload? tournament,
}) => AthleteAgendaItem(
  id: id,
  kind: kind,
  startsAt: start,
  endsAt: end,
  title: 'Compromisso',
  subtitle: 'Detalhe',
  statusLabel: status,
  accentColor: Colors.blue,
  rental: rental,
  classSession: klass,
  clubSession: club,
  friendlyMatch: friendly,
  tournament: tournament,
);

/// Reserva crua: nome da arena, quadra e parceiro à escolha.
AthleteAgendaItem _rental({
  String arena = 'Arena Litoral',
  String court = 'Quadra 1',
  int confirmed = 1,
  bool needsPayment = false,
  String? partner,
  String? partnerInitials,
}) => _item(
  AthleteAgendaItemKind.rental,
  _jan(12, 19),
  end: _jan(12, 20),
  rental: AthleteAgendaRentalPayload(
    bookingId: 'b',
    arenaName: arena,
    courtName: court,
    startAt: _jan(12, 19),
    endAt: _jan(12, 20),
    rawStatus: needsPayment ? 'pending_payment' : 'confirmed',
    confirmedParticipants: confirmed,
    stage: AthleteAgendaBookingStage.future,
    needsPayment: needsPayment,
    partnerName: partner,
    partnerInitials: partnerInitials,
  ),
);

/// Aula das [hour] às [hour]+1, com a entrada do servidor quando [withEntry].
AthleteAgendaItem _class({
  int day = 12,
  int hour = 19,
  bool isTeacher = false,
  bool withEntry = true,
  String status = 'AULA',
  String arena = 'CT Saque Forte',
  String court = 'Quadra 2',
  String teacher = 'Renata',
  String kind = 'regular',
  String? myMark,
  int? studentCount,
  String? trialCenterId,
}) {
  final hh = hour.toString().padLeft(2, '0');
  final endHh = (hour + 1).toString().padLeft(2, '0');
  return _item(
    AthleteAgendaItemKind.classSession,
    _jan(day, hour),
    end: _jan(day, hour + 1),
    status: status,
    klass: AthleteAgendaClassPayload(
      sessionId: 's',
      arenaName: arena,
      className: 'Turma',
      teacherName: teacher,
      courtName: court,
      isTeacher: isTeacher,
      kind: kind,
      myMark: myMark,
      studentCount: studentCount,
      trialCenterId: trialCenterId,
      entry: withEntry
          ? ClassAgendaEntry.fromMap({
              'sessionId': 's',
              'date': '2027-01-$day',
              'startTime': '$hh:00',
              'endTime': '$endHh:00',
              'role': isTeacher ? 'teacher' : 'student',
              'myMark': myMark,
            })
          : null,
    ),
  );
}

AthleteAgendaItem _challenge() =>
    _item(AthleteAgendaItemKind.challenge, _jan(12, 19), status: 'PENDENTE');

/// Sábado do torneio, 09:25 em São Paulo (as partidas guardam o instante).
final _saturday = DateTime.utc(2027, 1, 16, 12, 25);

AthleteNextMatch _next({
  DateTime? time,
  String? court,
  bool isCourtCall = false,
}) => AthleteNextMatch(
  match: TournamentMatch(
    id: 'm',
    tournamentId: 'open-verao',
    categoryId: 'misto-b',
    round: 1,
    matchType: 'Final',
    poolId: '',
    teamAId: 'eu',
    teamBId: 'outro',
    status: TournamentMatchStatus.scheduled,
    resultA: '',
    resultB: '',
    isGroupMatch: false,
    matchNumber: 1,
    scheduleTime: time,
    courtName: court,
  ),
  tournamentId: 'open-verao',
  tournamentName: 'Open de Verão',
  isCourtCall: isCourtCall,
);

AthleteAgendaItem _open({bool isLive = false, String categoryId = 'misto-b'}) =>
    agendaPassTournament(
      'open-verao',
      _jan(16),
      _jan(17),
      isLive: isLive,
      categoryId: categoryId,
    );

AgendaChargePendency _charge(
  String title,
  double amount, {
  AthleteChargeState state = AthleteChargeState.due,
}) => AgendaChargePendency(
  AthleteCharge(
    id: title,
    kind: AthleteChargeKind.classes,
    title: title,
    payee: 'Arena Litoral',
    amountReais: amount,
    state: state,
    target: const TrainingPlansTarget(),
  ),
);

(String, String, String, bool) _heroOf(AgendaPassHero h) =>
    (h.eyebrow, h.value, h.unit, h.isWord);

List<(String, String)> _pairs(List<AgendaPassField> fields) => [
  for (final f in fields) (f.label, f.value),
];

/// Confere principal e secundárias; nunca mais de 2 botões redondos.
void _expectActions(
  AgendaPassActions actions,
  AgendaPassActionKind? primary,
  List<AgendaPassActionKind> secondary, {
  String? label,
}) {
  expect(actions.primary?.kind, primary);
  expect([for (final a in actions.secondary) a.kind], secondary);
  expect(actions.secondary.length, lessThanOrEqualTo(2));
  if (label != null) expect(actions.primary?.label, label);
}

void main() {
  setUpAll(setUpAgendaPassTests);

  group('agendaPassMoment', () {
    test('antes, durante e depois, em cada tipo com hora marcada', () {
      final byKind = {
        'reserva': agendaPassRental('r', _jan(12, 19)),
        'aula': agendaPassClass('a', _jan(12, 19)),
        'clubinho': agendaPassClub('c', _jan(12, 19)),
        'bora jogar': agendaPassFriendly('b', _jan(12, 19)),
        'desafio': _challenge(),
      };
      for (final MapEntry(key: name, value: item) in byKind.entries) {
        AgendaPassMoment at(DateTime now) => agendaPassMoment(item, now: now);
        expect(at(_jan(12, 18, 59)), AgendaPassMoment.upcoming, reason: name);
        expect(at(_jan(12, 19, 30)), AgendaPassMoment.live, reason: name);
        expect(at(_jan(12, 21, 1)), AgendaPassMoment.done, reason: name);
      }
    });

    test('torneio: no 1º dia espera os jogos; do 2º em diante, rola', () {
      AgendaPassMoment at(DateTime now) => agendaPassMoment(_open(), now: now);
      expect(at(_jan(15, 23, 59)), AgendaPassMoment.upcoming);
      expect(at(_jan(16)), AgendaPassMoment.upcoming);
      expect(at(_jan(16, 23, 59)), AgendaPassMoment.upcoming);
      expect(at(_jan(17)), AgendaPassMoment.live);
      expect(at(_jan(17, 22)), AgendaPassMoment.live);
      expect(at(_jan(18)), AgendaPassMoment.done);
    });

    test('torneio com hora de começo rola a partir dela', () {
      final item = _item(
        AthleteAgendaItemKind.tournament,
        _jan(16, 9),
        end: _jan(16, 18),
        tournament: _open().tournament,
      );
      AgendaPassMoment at(DateTime now) => agendaPassMoment(item, now: now);
      expect(at(_jan(16, 8, 59)), AgendaPassMoment.upcoming);
      expect(at(_jan(16, 9)), AgendaPassMoment.live);
    });

    test('torneio marcado como ao vivo vale antes da data e no 1º dia', () {
      for (final now in [_now, _jan(16, 8)]) {
        expect(
          agendaPassMoment(_open(isLive: true), now: now),
          AgendaPassMoment.live,
        );
      }
    });

    test('torneio encerrado pelo organizador acabou, mesmo no dia', () {
      final item = agendaPassTournament(
        't',
        _jan(12),
        _jan(13),
        isCompleted: true,
      );
      expect(agendaPassMoment(item, now: _now), AgendaPassMoment.done);
    });

    test('reserva cancelada acabou, mesmo sendo amanhã', () {
      final item = agendaPassRental('r', _jan(13, 19), rawStatus: 'canceled');
      expect(agendaPassMoment(item, now: _now), AgendaPassMoment.done);
    });
  });

  group('buildAgendaPassDeck', () {
    List<String> ids(AgendaPassDeck deck) => [for (final i in deck.items) i.id];

    test('7 passes na ordem do relógio, aberto no próximo', () {
      final deck = buildAgendaPassDeck(agendaPassFixtureItems(), now: _now);
      expect(ids(deck), [
        'aula-12',
        'reserva-12',
        'clubinho-13',
        'aula-14',
        'bora-14',
        'open-verao',
        'reserva-19',
      ]);
      expect(deck.initialIndex, 1);
      expect(deck.isEmpty, isFalse);
    });

    test('compromisso em andamento é o passe da frente', () {
      final deck = buildAgendaPassDeck(
        agendaPassFixtureItems(),
        now: _jan(12, 19, 30),
      );
      expect(deck.items[deck.initialIndex].id, 'reserva-12');
    });

    test('hoje já feito e nada depois: abre no último', () {
      final deck = buildAgendaPassDeck([
        agendaPassClass('a', _jan(12, 7)),
        agendaPassRental('r', _jan(12, 10)),
      ], now: _now);
      expect(ids(deck), ['a', 'r']);
      expect(deck.initialIndex, 1);
    });

    test('sem compromisso: vazio, no índice 0', () {
      final deck = buildAgendaPassDeck(const [], now: _now);
      expect(deck.isEmpty, isTrue);
      expect(deck.initialIndex, 0);
    });

    test('torneio que começou ontem e segue hoje entra no começo de hoje', () {
      final deck = buildAgendaPassDeck([
        agendaPassRental('r', _jan(12, 19)),
        agendaPassTournament('t', _jan(11), _jan(12)),
      ], now: _now);
      expect(ids(deck), ['t', 'r']);
      expect(deck.initialIndex, 0);
    });
  });

  test('agendaPassKindLabel nomeia cada tipo', () {
    expect(agendaPassKindLabel(_rental()), 'Reserva');
    expect(agendaPassKindLabel(_class()), 'Aula');
    expect(agendaPassKindLabel(_class(kind: 'trial')), 'Experimental');
    expect(agendaPassKindLabel(_open()), 'Torneio');
    expect(agendaPassKindLabel(agendaPassClub('c', _now)), 'Clubinho');
    expect(agendaPassKindLabel(agendaPassFriendly('b', _now)), 'Bora Jogar');
    expect(agendaPassKindLabel(_challenge()), 'Desafio');
  });

  group('agendaPassWhenLabel', () {
    String rentalOn(DateTime start, {DateTime? now}) =>
        agendaPassWhenLabel(agendaPassRental('r', start), now: now ?? _now);

    test('hoje, amanhã e outro dia', () {
      expect(rentalOn(_jan(12, 19)), 'Hoje · ter 12/01');
      expect(rentalOn(_jan(13, 19)), 'Amanhã · qua 13/01');
      expect(rentalOn(_jan(14, 19)), 'qui · 14/01');
    });

    test('torneio de 2 dias: período antes, dia do evento durante', () {
      String at(DateTime now) => agendaPassWhenLabel(_open(), now: now);
      expect(at(_now), 'sáb 16 a dom 17/01');
      expect(at(_jan(16, 9)), 'Dia 1 de 2');
      expect(at(_jan(17, 9)), 'Dia 2 de 2');
      expect(at(_jan(18, 9)), 'sáb 16 a dom 17/01');
    });

    test('torneio de um dia usa o rótulo de dia', () {
      final item = agendaPassTournament('t', _jan(13), _jan(13));
      expect(agendaPassWhenLabel(item, now: _now), 'Amanhã · qua 13/01');
    });

    test('reserva que atravessa a meia-noite, ainda rolando, é de hoje', () {
      final late = _item(
        AthleteAgendaItemKind.friendlyMatch,
        _jan(12, 23, 30),
        end: _jan(13, 0, 30),
      );
      expect(
        agendaPassWhenLabel(late, now: _jan(13, 0, 10)),
        'Hoje · qua 13/01',
      );
    });

    test('compromisso que acabou em outro dia mostra a data dele', () {
      expect(rentalOn(_jan(9, 9)), 'sáb · 09/01');
    });
  });

  group('agendaPassDayCount', () {
    test('conta os dias do torneio; o resto é sempre 1', () {
      expect(agendaPassDayCount(_open()), 2);
      expect(agendaPassDayCount(agendaPassRental('r', _jan(12, 23, 30))), 1);
      final noEnd = _item(AthleteAgendaItemKind.tournament, _jan(16));
      expect(agendaPassDayCount(noEnd), 1);
    });

    test('fim gravado antes do começo não dá número negativo', () {
      final broken = agendaPassTournament('t', _jan(16), _jan(14));
      expect(agendaPassDayCount(broken), 1);
    });
  });

  group('agendaPassCountdown', () {
    test('minutos até 59, daí em diante horas', () {
      expect(agendaPassCountdown(const Duration(minutes: 100)), '1h40');
      expect(agendaPassCountdown(const Duration(minutes: 59)), '59');
      expect(agendaPassCountdown(const Duration(minutes: 60)), '1h00');
      expect(agendaPassCountdown(const Duration(hours: 23)), '23h00');
    });

    test('arredonda para cima, também na fração de segundo', () {
      expect(agendaPassCountdown(const Duration(seconds: 30)), '1');
      expect(agendaPassCountdown(const Duration(milliseconds: 400)), '1');
      expect(agendaPassCountdown(const Duration(milliseconds: 60500)), '2');
      expect(
        agendaPassCountdown(const Duration(minutes: 59, seconds: 1)),
        '1h00',
      );
    });

    test('tempo esgotado é zero, nunca negativo', () {
      expect(agendaPassCountdown(Duration.zero), '0');
      expect(agendaPassCountdown(const Duration(minutes: -5)), '0');
    });
  });

  group('agendaPassHero antes', () {
    AgendaPassHero rentalAt(DateTime start, {DateTime? now}) =>
        agendaPassHero(agendaPassRental('r', start), now: now ?? _now);

    test('hoje: conta regressiva', () {
      final hero = rentalAt(_jan(12, 19));
      expect(_heroOf(hero), ('COMEÇA EM', '1h40', 'min', false));
      expect(hero.spoken, '1h40 min');
    });

    test('amanhã: a hora; a partir de depois de amanhã: os dias', () {
      final tomorrow = rentalAt(_jan(13, 18, 30));
      expect(_heroOf(tomorrow), ('AMANHÃ ÀS', '18:30', '', false));
      expect(tomorrow.spoken, '18:30');
      expect(_heroOf(rentalAt(_jan(14, 7))), ('FALTAM', '2', 'dias', false));
      expect(_heroOf(rentalAt(_jan(19, 19))), ('FALTAM', '7', 'dias', false));
    });

    test('jogo 00:30: conta em minutos só nas 3h antes', () {
      final start = _jan(13, 0, 30);
      final limit = start.subtract(kAgendaPassCountdownAcrossMidnight);
      expect(_heroOf(rentalAt(start, now: _jan(12, 23, 50))), (
        'COMEÇA EM',
        '40',
        'min',
        false,
      ));
      expect(_heroOf(rentalAt(start, now: limit)), (
        'COMEÇA EM',
        '3h00',
        'min',
        false,
      ));
      final before = limit.subtract(const Duration(minutes: 1));
      expect(_heroOf(rentalAt(start, now: before)), (
        'AMANHÃ ÀS',
        '00:30',
        '',
        false,
      ));
    });

    test(
      'torneio de dia inteiro: dias, amanhã, hoje e, no 2º dia, ao vivo',
      () {
        AgendaPassHero at(DateTime now) => agendaPassHero(_open(), now: now);
        expect(_heroOf(at(_now)), ('FALTAM', '4', 'dias', false));
        expect(_heroOf(at(_jan(15, 20))), ('COMEÇA', 'Amanhã', '', true));
        expect(_heroOf(at(_jan(16, 8))), ('COMEÇA', 'Hoje', '', true));
        expect(_heroOf(at(_jan(17, 8))), (
          'TORNEIO EM ANDAMENTO',
          'Ao vivo',
          '',
          true,
        ));
      },
    );
  });

  group('agendaPassHero durante', () {
    test('cada tipo diz o que está rolando', () {
      String eyebrow(AthleteAgendaItem item) {
        final hero = agendaPassHero(item, now: _jan(12, 19, 30));
        expect((hero.value, hero.isWord), ('Agora', true));
        return hero.eyebrow;
      }

      final start = _jan(12, 19);
      expect(eyebrow(agendaPassRental('r', start)), 'JOGO EM ANDAMENTO');
      expect(eyebrow(agendaPassFriendly('b', start)), 'JOGO EM ANDAMENTO');
      expect(eyebrow(agendaPassClass('a', start)), 'AULA EM ANDAMENTO');
      expect(eyebrow(agendaPassClub('c', start)), 'CLUBINHO EM ANDAMENTO');
    });

    AgendaPassHero live(AthleteNextMatch next) =>
        agendaPassHero(_open(isLive: true), now: _saturday, nextMatch: next);

    test('torneio ao vivo no 1º dia, sem partida marcada', () {
      final hero = agendaPassHero(_open(isLive: true), now: _saturday);
      expect((hero.eyebrow, hero.value), ('TORNEIO EM ANDAMENTO', 'Ao vivo'));
    });

    test('chamada de quadra mostra a quadra; sem quadra, "Sua vez"', () {
      const eyebrow = 'CHAMADA PARA A QUADRA · FINAL';
      expect(_heroOf(live(_next(court: '1', isCourtCall: true))), (
        eyebrow,
        'Quadra 1',
        '',
        true,
      ));
      expect(live(_next(isCourtCall: true)).value, 'Sua vez');
    });

    test('próxima partida com horário: conta regressiva', () {
      final hero = live(_next(time: DateTime.utc(2027, 1, 16, 12, 40)));
      expect(_heroOf(hero), ('PRÓXIMA PARTIDA · FINAL', '15', 'min', false));
    });

    test('partida atrasada: a hora marcada', () {
      final hero = live(_next(time: DateTime.utc(2027, 1, 16, 12)));
      expect((hero.value, hero.unit, hero.isWord), ('09:00', '', false));
    });

    test('partida sem horário: a definir', () {
      final hero = live(_next());
      expect((hero.value, hero.isWord), ('A definir', true));
    });

    test('partida de outro dia: data e hora, em fonte de palavra', () {
      final later = live(_next(time: DateTime.utc(2027, 1, 17, 13)));
      expect((later.value, later.isWord), ('17/01 · 10:00', true));
      final before = live(_next(time: DateTime.utc(2027, 1, 15, 13)));
      expect((before.value, before.isWord), ('15/01 · 10:00', true));
    });
  });

  group('agendaPassHero depois', () {
    test('reserva: placar lançado, a lançar ou sem saber', () {
      (String, String) hero(bool? launched) {
        final h = agendaPassHero(
          agendaPassRental('r', _jan(12, 10)),
          now: _now,
          resultLaunched: launched,
        );
        expect(h.isWord, isTrue);
        return (h.eyebrow, h.value);
      }

      expect(hero(true), ('PLACAR LANÇADO', 'Feito'));
      expect(hero(false), ('JOGO ENCERRADO', 'E o placar?'));
      expect(hero(null), ('JOGO ENCERRADO', 'Encerrado'));
    });

    (String, String) done(AthleteAgendaItem item) {
      final h = agendaPassHero(item, now: _now);
      expect(h.isWord, isTrue);
      return (h.eyebrow, h.value);
    }

    test('reserva cancelada não pergunta o placar', () {
      final item = agendaPassRental('r', _jan(12, 10), rawStatus: 'canceled');
      expect(done(item), ('ENCERRADO', 'Cancelado'));
    });

    test('aula: presente, falta e cancelada', () {
      expect(done(agendaPassClass('a', _jan(12, 7), myMark: 'present')), (
        'VOCÊ FOI À AULA',
        'Presente',
      ));
      expect(
        done(
          agendaPassClass(
            'a',
            _jan(12, 7),
            myMark: 'absent',
            statusLabel: 'FALTA',
          ),
        ),
        ('AULA ENCERRADA', 'Falta'),
      );
      expect(done(_class(hour: 7, status: 'CANCELADA')), (
        'AULA ENCERRADA',
        'Cancelada',
      ));
    });

    test('status de antes do compromisso não vira resultado', () {
      expect(done(_class(hour: 7)), ('AULA ENCERRADA', 'Encerrada'));
      expect(
        done(_class(hour: 7, isTeacher: true, status: 'VOCÊ DÁ AULA')).$2,
        'Encerrada',
      );
      expect(done(agendaPassClub('c', _jan(12, 7))), (
        'ENCERRADO',
        'Encerrado',
      ));
      expect(done(agendaPassFriendly('b', _jan(12, 7))).$2, 'Encerrado');
      expect(
        done(
          _item(AthleteAgendaItemKind.challenge, _jan(12, 7), status: ''),
        ).$2,
        'Encerrado',
      );
    });

    test('Bora Jogar esperando avaliação e torneio encerrado', () {
      final review = _item(
        AthleteAgendaItemKind.friendlyMatch,
        _jan(12, 7),
        status: 'AVALIAR',
      );
      expect(done(review), ('ENCERRADO', 'Avaliar'));
      final over = agendaPassTournament(
        't',
        _jan(11),
        _jan(12),
        isCompleted: true,
      );
      expect(done(over), ('ENCERRADO', 'Encerrado'));
    });
  });

  group('agendaPassDayLine', () {
    AgendaPassDayLine line(
      AthleteAgendaItem item, {
      List<AthleteAgendaItem>? deck,
      DateTime? now,
    }) => agendaPassDayLine(item, deck: deck ?? [item], now: now ?? _now)!;

    test('compromissos do dia sobre as horas, com o deste passe marcado', () {
      final deck = buildAgendaPassDeck(
        agendaPassFixtureItems(),
        now: _now,
      ).items;
      final result = line(deck[1], deck: deck);

      expect(result.isDaySpan, isFalse);
      expect([for (final b in result.blocks) b.label], ['07:00', '19:00']);
      expect([for (final b in result.blocks) b.isThis], [false, true]);
      // Janela das 06h às 22h: 16 horas.
      expect(result.blocks.first.start, closeTo(1 / 16, 1e-9));
      expect(result.blocks.last.start, closeTo(13 / 16, 1e-9));
      expect(result.blocks.last.end, closeTo(14 / 16, 1e-9));
      expect(result.nowFraction, closeTo((11 + 20 / 60) / 16, 1e-9));
    });

    test('o agora só aparece hoje', () {
      expect(line(agendaPassClass('a', _jan(14, 7))).nowFraction, isNull);
    });

    test('o agora fora da janela encosta na ponta', () {
      final item = agendaPassRental('r', _jan(12, 19));
      expect(line(item, now: _jan(12, 4)).nowFraction, 0);
      expect(line(item, now: _jan(12, 23)).nowFraction, 1);
    });

    test('jogo às 05:30 estica o começo; jogo até 23:30, o fim', () {
      final early = line(agendaPassRental('r', _jan(12, 5, 30)));
      expect(early.blocks.single.start, closeTo(0.5 / 17, 1e-9));
      final late = line(agendaPassRental('r', _jan(12, 22, 30)));
      expect(late.blocks.single.start, closeTo(16.5 / 17.5, 1e-9));
      expect(late.blocks.single.end, 1);
    });

    test('item sem fim ocupa as mesmas 2h em que conta como ao vivo', () {
      final item = _item(AthleteAgendaItemKind.friendlyMatch, _jan(12, 16));
      final result = line(item);
      final block = result.blocks.single;
      expect(agendaPassMoment(item, now: _now), AgendaPassMoment.live);
      expect(block.end - block.start, closeTo(2 / 16, 1e-9));
      expect(result.nowFraction, lessThan(block.end));
    });

    test('item fora do baralho entra; torneio e outro dia ficam de fora', () {
      final item = agendaPassRental('r', _jan(16, 19));
      final result = line(
        item,
        deck: [_open(), agendaPassClass('a', _jan(14, 7))],
      );
      expect(result.blocks.single.isThis, isTrue);
    });

    test('torneio de 2 dias: um trecho por dia e o progresso', () {
      final before = line(_open());
      expect(before.isDaySpan, isTrue);
      expect([for (final b in before.blocks) b.label], ['sáb 16', 'dom 17']);
      expect(before.blocks.every((b) => b.isThis), isTrue);
      expect(before.nowFraction, isNull);

      final first = line(_open(), now: _jan(16, 12));
      expect([for (final b in first.blocks) b.isThis], [true, false]);
      expect(first.nowFraction, closeTo(0.25, 1e-9));

      final second = line(_open(), now: _jan(17, 12));
      expect([for (final b in second.blocks) b.isThis], [false, true]);
      expect(second.nowFraction, closeTo(0.75, 1e-9));

      final after = line(_open(), now: _jan(18, 12));
      expect(after.blocks.every((b) => b.isThis), isTrue);
      expect(after.nowFraction, isNull);
    });

    // Só morde com o aparelho em fuso com horário de verão (o dia 01/11/2026
    // tem 25h em Nova York): `TZ=America/New_York flutter test`.
    test('virada do horário de verão não repete dia no torneio', () {
      final item = agendaPassTournament(
        't',
        DateTime(2026, 10, 31),
        DateTime(2026, 11, 2),
      );
      expect(
        [for (final b in line(item).blocks) b.label],
        ['sáb 31', 'dom 1', 'seg 2'],
      );
    });

    test('torneio de um dia: um trecho só', () {
      final item = agendaPassTournament('t', _jan(12), _jan(12));
      final result = line(item);
      expect(result.isDaySpan, isTrue);
      expect(result.blocks.single.label, 'ter 12');
      expect(result.blocks.single.isThis, isTrue);
    });

    test('torneio de 30 dias: 5 trechos e o último avisa quantos faltam', () {
      final blocks = line(
        agendaPassTournament('t', _jan(1), _jan(30)),
        now: DateTime(2026, 12, 20),
      ).blocks;
      expect(blocks, hasLength(kAgendaPassMaxDayBlocks));
      expect(
        [for (final b in blocks) b.label],
        ['sex 1', 'sáb 2', 'dom 3', 'seg 4', '+26 dias'],
      );
      expect(blocks.last.end, 1);
    });

    test('torneio de 30 dias: o agora cai dentro do trecho marcado', () {
      final item = agendaPassTournament('t', _jan(1), _jan(30));
      for (final day in [1, 3, 4, 5, 12, 30]) {
        final result = line(item, now: _jan(day, 12));
        final current = result.blocks.singleWhere((b) => b.isThis);
        expect(
          result.nowFraction,
          inInclusiveRange(current.start, current.end),
          reason: 'dia $day',
        );
      }
    });
  });

  group('agendaPassFields', () {
    List<(String, String)> of(
      AthleteAgendaItem item, {
      AgendaRainBadge? rain,
      AthleteNextMatch? next,
      DateTime? now,
    }) {
      final fields = agendaPassFields(
        item,
        now: now ?? _now,
        rain: rain,
        nextMatch: next,
      );
      expect(fields.length, lessThanOrEqualTo(3));
      return _pairs(fields);
    }

    test('reserva: horário, quadra e chuva só com previsão', () {
      final item = agendaPassRental('r', _jan(12, 19));
      const time = ('HORÁRIO', '19:00 às 20:00');
      const court = ('QUADRA', 'Quadra 3');
      expect(of(item), [time, court]);
      expect(of(item, rain: const AgendaRainBadge(rainy: true, label: '')), [
        time,
        court,
        ('PREVISÃO', 'Pode chover'),
      ]);
      expect(
        of(item, rain: const AgendaRainBadge(rainy: false, label: '')).last,
        ('PREVISÃO', 'Sem chuva'),
      );
    });

    test('reserva sem nome de quadra não mostra "QUADRA: Quadra"', () {
      expect(of(_rental(court: 'Quadra')), [('HORÁRIO', '19:00 às 20:00')]);
      expect(of(_rental(court: ' ')), [('HORÁRIO', '19:00 às 20:00')]);
    });

    test('aula do aluno e do professor', () {
      expect(of(_class()), [
        ('HORÁRIO', '19:00 às 20:00'),
        ('QUADRA', 'Quadra 2'),
        ('PROFESSOR', 'Renata'),
      ]);
      expect(of(_class(isTeacher: true, studentCount: 8)).last, (
        'ALUNOS',
        '8',
      ));
      expect(of(_class(isTeacher: true)), hasLength(2));
    });

    test('aula sem quadra mostra o local, se tiver nome', () {
      expect(of(_class(court: ''))[1], ('LOCAL', 'CT Saque Forte'));
      expect(of(_class(court: '', arena: 'Arena', teacher: '')), [
        ('HORÁRIO', '19:00 às 20:00'),
      ]);
    });

    test('experimental em centro: o lugar é local, não quadra', () {
      final item = _class(
        kind: 'trial',
        court: 'Praia do Farol',
        trialCenterId: 'ct',
        withEntry: false,
      );
      expect(of(item)[1], ('LOCAL', 'Praia do Farol'));
    });

    test('Clubinho: a vaga depende do Pix', () {
      expect(of(agendaPassClub('c', _jan(13, 18, 30))), [
        ('HORÁRIO', '18:30 às 20:00'),
        ('VAGA', 'Falta o Pix'),
      ]);
      expect(
        of(agendaPassClub('c', _jan(13, 18), pendingPayment: false)).last,
        ('VAGA', 'Garantida'),
      );
    });

    test('Bora Jogar e desafio; sem fim, só a hora de começo', () {
      expect(of(agendaPassFriendly('b', _jan(14, 20))), [
        ('HORÁRIO', '20:00 às 21:00'),
        ('COM', 'Marina Prado'),
      ]);
      expect(of(_challenge()), [('HORÁRIO', '19:00')]);
    });

    test('torneio: quando e categoria', () {
      expect(of(_open()), [
        ('QUANDO', 'Dia todo, 2 dias'),
        ('CATEGORIA', 'Misto B'),
      ]);
      expect(of(agendaPassTournament('t', _jan(16), _jan(16))).first, (
        'QUANDO',
        'Dia todo',
      ));
      expect(of(_item(AthleteAgendaItemKind.tournament, _jan(16, 9))), [
        ('QUANDO', '09:00'),
      ]);
    });

    test('torneio com próxima partida: horário, quadra e categoria', () {
      final time = DateTime.utc(2027, 1, 16, 12, 40);
      expect(
        of(
          _open(),
          next: _next(time: time, court: '1'),
          now: _saturday,
        ),
        [
          ('HORÁRIO', '09:40'),
          ('QUADRA', 'Quadra 1'),
          ('CATEGORIA', 'Misto B'),
        ],
      );
      expect(of(_open(), next: _next(), now: _saturday), [
        ('CATEGORIA', 'Misto B'),
      ]);
    });
  });

  group('agendaPassFooter', () {
    test('reserva: confirmados, parceiro ou só você', () {
      final four = agendaPassFooter(agendaPassRental('r', _jan(12, 19)));
      expect(four.note, '4 confirmados');
      expect(four.initials, ['VC']);
      expect(four.badge, isNull);

      final two = agendaPassFooter(_rental(partner: 'Bruno S.'));
      expect(two.note, 'Você e Bruno S.');
      expect(two.initials, ['VC', 'BS']);

      final given = agendaPassFooter(
        _rental(partner: 'Bruno S.', partnerInitials: 'BR'),
      );
      expect(given.initials.last, 'BR');

      expect(agendaPassFooter(_rental()).note, 'Só você por enquanto');
    });

    test('reserva a pagar leva o selo', () {
      expect(
        agendaPassFooter(_rental(needsPayment: true)).badge,
        'Falta pagar',
      );
    });

    test('aula: professor, quem dá a aula ou o status', () {
      final student = agendaPassFooter(_class());
      expect(student.note, 'Prof. Renata');
      expect(student.initials, ['R']);

      final teacher = agendaPassFooter(_class(isTeacher: true));
      expect(teacher.note, 'Você dá esta aula');
      expect(teacher.initials, [kAgendaPassSelfInitials]);

      final nobody = agendaPassFooter(
        _class(teacher: ' ', status: 'AGUARDANDO O CENTRO'),
      );
      expect(nobody.note, 'Aguardando o centro');
      expect(nobody.initials, isEmpty);
    });

    test('Clubinho: a frase muda com o Pix', () {
      expect(
        agendaPassFooter(agendaPassClub('c', _now)).note,
        'A vaga só fica sua depois do Pix',
      );
      expect(
        agendaPassFooter(agendaPassClub('c', _now, pendingPayment: false)).note,
        'Você está na lista',
      );
    });

    test('Bora Jogar, torneio e desafio mostram o status', () {
      final friendly = agendaPassFooter(agendaPassFriendly('b', _now));
      expect(friendly.note, 'Confirmado');
      expect(friendly.initials, ['VC', 'MP']);

      final alone = _item(
        AthleteAgendaItemKind.friendlyMatch,
        _now,
        friendly: const AthleteAgendaFriendlyMatchPayload(
          matchId: 'm',
          otherName: '  ',
        ),
      );
      expect(agendaPassFooter(alone).initials, ['VC']);

      expect(agendaPassFooter(_open()).note, 'Inscrito');
      expect(agendaPassFooter(_challenge()).note, 'Pendente');
    });
  });

  group('agendaPassActions da reserva', () {
    AgendaPassActions of(
      AthleteAgendaItem item, {
      DateTime? now,
      bool draft = false,
    }) => agendaPassActions(item, now: now ?? _now, hasScoreDraft: draft);

    test('a pagar: Pagar com o valor, caminho e calendário', () {
      final item = agendaPassRental(
        'r',
        _jan(12, 19),
        rawStatus: 'pending_payment',
        needsPayment: true,
        amountReais: 60,
      );
      _expectActions(of(item), AgendaPassActionKind.pay, [
        AgendaPassActionKind.directions,
        AgendaPassActionKind.addToCalendar,
      ], label: r'Pagar R$ 60');
    });

    test('a pagar com centavos: vírgula e duas casas', () {
      final item = agendaPassRental(
        'r',
        _jan(12, 19),
        rawStatus: 'pending_payment',
        needsPayment: true,
        amountReais: 52.5,
      );
      expect(of(item).primary?.label, r'Pagar R$ 52,50');
    });

    test('a pagar sem nome de arena: não oferece "Como chegar"', () {
      _expectActions(
        of(_rental(arena: 'Arena', needsPayment: true)),
        AgendaPassActionKind.pay,
        [AgendaPassActionKind.addToCalendar],
        label: 'Pagar',
      );
    });

    test('até 48h antes, o caminho; mais longe, o calendário', () {
      final limit = agendaPassRental('r', _now.add(const Duration(hours: 48)));
      _expectActions(of(limit), AgendaPassActionKind.directions, [
        AgendaPassActionKind.addToCalendar,
        AgendaPassActionKind.postBookingStory,
      ]);
      final far = agendaPassRental('r', _now.add(const Duration(hours: 49)));
      _expectActions(of(far), AgendaPassActionKind.addToCalendar, [
        AgendaPassActionKind.directions,
        AgendaPassActionKind.postBookingStory,
      ]);
    });

    test('pagamento em processamento: sem story', () {
      final item = agendaPassRental('r', _jan(12, 19), rawStatus: 'processing');
      _expectActions(of(item), AgendaPassActionKind.directions, [
        AgendaPassActionKind.addToCalendar,
      ]);
    });

    test('ao vivo: marcar ou digitar; com rascunho, continuar', () {
      final item = agendaPassRental('r', _jan(12, 17));
      const typed = [AgendaPassActionKind.scoreTyped];
      _expectActions(of(item), AgendaPassActionKind.scoreLive, typed);
      _expectActions(
        of(item, draft: true),
        AgendaPassActionKind.continueScoring,
        typed,
      );
    });

    test('encerrada: lançar placar e story; com rascunho, continuar', () {
      final item = agendaPassRental('r', _jan(12, 10));
      _expectActions(of(item), AgendaPassActionKind.launchScore, [
        AgendaPassActionKind.postResultStory,
      ]);
      _expectActions(
        of(item, draft: true),
        AgendaPassActionKind.continueScoring,
        [AgendaPassActionKind.scoreTyped],
      );
    });

    test('cancelada ou nunca paga: só o detalhe', () {
      for (final status in ['canceled', 'pending_payment']) {
        final item = agendaPassRental('r', _jan(12, 10), rawStatus: status);
        _expectActions(of(item, draft: true), AgendaPassActionKind.openDetail, [
          // Sem placar nem story: a reserva não aconteceu.
        ]);
      }
    });
  });

  group('agendaPassActions da aula', () {
    AgendaPassActions of(AthleteAgendaItem item, {DateTime? now}) =>
        agendaPassActions(item, now: now ?? _now);

    test('aluno antes: caminho, calendário e a aula', () {
      _expectActions(of(_class()), AgendaPassActionKind.directions, [
        AgendaPassActionKind.addToCalendar,
        AgendaPassActionKind.openDetail,
      ]);
    });

    test('professor antes: sem o detalhe, que é do aluno', () {
      _expectActions(
        of(_class(isTeacher: true)),
        AgendaPassActionKind.directions,
        [AgendaPassActionKind.addToCalendar],
      );
    });

    test('durante: aluno vê a aula; professor não tem ação', () {
      final now = _jan(12, 19, 30);
      _expectActions(
        of(_class(), now: now),
        AgendaPassActionKind.openDetail,
        [],
      );
      _expectActions(of(_class(isTeacher: true), now: now), null, []);
    });

    test('depois: o story libera para o aluno que não faltou', () {
      _expectActions(of(_class(hour: 7)), AgendaPassActionKind.postClassStory, [
        AgendaPassActionKind.openDetail,
      ]);
      _expectActions(
        of(_class(hour: 7, myMark: 'absent')),
        AgendaPassActionKind.openDetail,
        [],
      );
      _expectActions(of(_class(hour: 7, isTeacher: true)), null, []);
    });

    test('experimental em centro: a página do centro, a qualquer hora', () {
      for (final hour in [7, 19]) {
        final item = _class(
          hour: hour,
          kind: 'trial',
          trialCenterId: 'ct',
          withEntry: false,
        );
        _expectActions(
          of(item),
          AgendaPassActionKind.openDetail,
          [],
          label: 'Ver no centro',
        );
      }
    });

    test('sem lugar nem fim: o calendário, e a aula ao lado', () {
      final item = _class(arena: 'Arena');
      final noEnd = _item(
        AthleteAgendaItemKind.classSession,
        _jan(12, 19),
        klass: item.classSession,
      );
      _expectActions(of(noEnd), AgendaPassActionKind.addToCalendar, [
        AgendaPassActionKind.openDetail,
      ]);
    });
  });

  group('agendaPassActions dos outros tipos', () {
    AgendaPassActions of(AthleteAgendaItem item, {DateTime? now}) =>
        agendaPassActions(item, now: now ?? _now);

    test('Clubinho com Pix pendente: pagar e o caminho', () {
      _expectActions(
        of(agendaPassClub('c', _jan(13, 18, 30))),
        AgendaPassActionKind.pay,
        [AgendaPassActionKind.directions, AgendaPassActionKind.addToCalendar],
        label: 'Pagar Pix',
      );
    });

    test('Clubinho pago: caminho, calendário e a página dele', () {
      _expectActions(
        of(agendaPassClub('c', _jan(13, 18, 30), pendingPayment: false)),
        AgendaPassActionKind.directions,
        [AgendaPassActionKind.addToCalendar, AgendaPassActionKind.openDetail],
      );
    });

    test('Clubinho rolando ou encerrado: só a página, sem Pix', () {
      for (final hour in [7, 17]) {
        _expectActions(
          of(agendaPassClub('c', _jan(12, hour))),
          AgendaPassActionKind.openDetail,
          [],
          label: 'Ver Clubinho',
        );
      }
    });

    test('Bora Jogar: calendário só antes, mesmo sem hora de fim', () {
      _expectActions(
        of(agendaPassFriendly('b', _jan(14, 20))),
        AgendaPassActionKind.openDetail,
        [AgendaPassActionKind.addToCalendar],
        label: 'Ver jogo',
      );
      _expectActions(
        of(agendaPassFriendly('b', _jan(12, 7))),
        AgendaPassActionKind.openDetail,
        [],
      );
      _expectActions(
        of(_item(AthleteAgendaItemKind.friendlyMatch, _jan(14, 20))),
        AgendaPassActionKind.openDetail,
        [AgendaPassActionKind.addToCalendar],
      );
    });

    test('desafio: ver desafio', () {
      _expectActions(
        of(_challenge()),
        AgendaPassActionKind.openDetail,
        [],
        label: 'Ver desafio',
      );
    });

    test('torneio: detalhe antes, chave ao vivo, detalhe no fim', () {
      for (final now in [_now, _jan(16, 9)]) {
        _expectActions(
          of(_open(), now: now),
          AgendaPassActionKind.tournamentDetail,
          [AgendaPassActionKind.tournamentBracket],
        );
      }
      for (final (isLive, day) in [(true, 16), (false, 17)]) {
        _expectActions(
          of(_open(isLive: isLive), now: _jan(day, 9)),
          AgendaPassActionKind.tournamentBracket,
          [AgendaPassActionKind.tournamentDetail],
        );
      }
      _expectActions(
        of(_open(), now: _jan(18)),
        AgendaPassActionKind.tournamentDetail,
        [],
      );
    });

    test('torneio sem categoria nunca oferece a chave', () {
      for (final isLive in [false, true]) {
        _expectActions(
          of(_open(categoryId: ' ', isLive: isLive)),
          AgendaPassActionKind.tournamentDetail,
          [],
        );
      }
    });
  });

  group('lugar e calendário', () {
    test('o lugar vem da reserva, da aula ou do Clubinho', () {
      expect(agendaItemVenueName(_rental()), 'Arena Litoral');
      expect(agendaItemVenueName(_class()), 'CT Saque Forte');
      expect(agendaItemVenueName(agendaPassClub('c', _now)), 'Arena Litoral');
    });

    test('sem lugar: torneio, Bora Jogar, vazio e o genérico "Arena"', () {
      expect(agendaItemVenueName(_open()), isNull);
      expect(agendaItemVenueName(agendaPassFriendly('b', _now)), isNull);
      expect(agendaItemVenueName(_rental(arena: ' ')), isNull);
      expect(agendaItemVenueName(_rental(arena: 'Arena')), isNull);
    });

    test('reserva vira evento com título, local e horário', () {
      final url = agendaItemCalendarUrl(agendaPassRental('r', _jan(12, 19)));
      final uri = Uri.parse(url!);
      expect(uri.host, 'calendar.google.com');
      expect(uri.queryParameters['text'], 'Reserva · Arena Pé na Areia');
      expect(uri.queryParameters['location'], 'Arena Pé na Areia');
      expect(uri.queryParameters['details'], 'Quadra 3');
      expect(uri.queryParameters['dates'], '20270112T190000/20270112T200000');
    });

    test('sem hora de fim, o evento dura 1 hora, também à meia-noite', () {
      String? dates(DateTime start) {
        final item = _item(AthleteAgendaItemKind.friendlyMatch, start);
        final uri = Uri.parse(agendaItemCalendarUrl(item)!);
        return uri.queryParameters['dates'];
      }

      expect(dates(_jan(14, 20)), '20270114T200000/20270114T210000');
      expect(dates(_jan(14, 23, 30)), '20270114T233000/20270115T003000');
    });

    test('torneio não tem evento', () {
      expect(agendaItemCalendarUrl(_open()), isNull);
    });
  });

  group('agendaPendencySummary', () {
    const invite = AgendaInvitePendency(inviteId: 'i', inviterName: 'Marina');

    test('nada pendente: null', () {
      expect(agendaPendencySummary(const []), isNull);
    });

    test('conta tudo, soma só as cobranças e fala da primeira', () {
      final summary = agendaPendencySummary([
        _charge('Reserva', 60),
        invite,
        _charge('Mensalidade', 180.5),
      ])!;
      expect(summary.count, 3);
      expect(summary.totalReais, closeTo(240.5, 1e-9));
      expect(summary.headline, 'Reserva');
    });

    test('cobrança vencida diz que venceu', () {
      final summary = agendaPendencySummary([
        _charge('Mensalidade', 180, state: AthleteChargeState.overdue),
      ])!;
      expect(summary.headline, 'Mensalidade venceu');
    });

    test('convite primeiro: de quem é, sem valor', () {
      final summary = agendaPendencySummary(const [invite])!;
      expect(summary.headline, 'Convite de dupla de Marina');
      expect(summary.totalReais, 0);
    });

    test('convite sem nome não deixa a frase pela metade', () {
      final summary = agendaPendencySummary(const [
        AgendaInvitePendency(inviteId: 'i', inviterName: ' '),
      ])!;
      expect(summary.headline, 'Convite de dupla');
    });

    test('vaga aberta sobe para a frase e entra na conta', () {
      final schedule = agendaPendencySummary(
        [_charge('Mensalidade', 180)],
        scheduleOffer: true,
        waitlistOffer: true,
      )!;
      expect(schedule.count, 3);
      expect(schedule.totalReais, 180);
      expect(schedule.headline, 'Abriu vaga no seu horário');

      final waitlist = agendaPendencySummary(const [], waitlistOffer: true)!;
      expect(waitlist.count, 1);
      expect(waitlist.headline, 'Abriu vaga na lista de espera');
    });
  });

  test('agendaPassPeekItem: o seguinte; no último ou vazio, nada', () {
    final deck = buildAgendaPassDeck(agendaPassFixtureItems(), now: _now);
    expect(agendaPassPeekItem(deck, deck.initialIndex)?.id, 'clubinho-13');
    expect(agendaPassPeekItem(deck, deck.items.length - 1), isNull);
    final empty = buildAgendaPassDeck(const [], now: _now);
    expect(agendaPassPeekItem(empty, empty.initialIndex), isNull);
  });
}
