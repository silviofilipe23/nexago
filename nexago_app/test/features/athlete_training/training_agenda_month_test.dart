import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/domain/athlete_training.dart';
import 'package:nexago_app/features/athlete_training/domain/training_agenda_month.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';

const _today = '2027-01-14';

// Qui 14/01/2027 15:48 em São Paulo.
final _now = DateTime.utc(2027, 1, 14, 18, 48);

TrainingSession _t(
  String dateKey, {
  String time = '19:00',
  TrainingState state = TrainingState.scheduled,
  TrainingSource source = TrainingSource.arenaClass,
  String title = 'Turma Intermediário B',
  String professor = 'Thiago Alves',
}) {
  final d = DateTime.parse(dateKey);
  final parts = time.split(':').map(int.parse).toList();
  final start = nexagoEventDateTime(
    year: d.year,
    month: d.month,
    day: d.day,
    hour: parts[0],
    minute: parts[1],
  );
  return TrainingSession(
    id: '$dateKey-$time',
    source: source,
    title: title,
    professorName: professor,
    dateKey: dateKey,
    startTime: time,
    startAt: start,
    endAt: start.add(const Duration(hours: 1)),
    state: state,
  );
}

void main() {
  setUpAll(initializeNexagoEventTimezone);

  group('janela de dados', () {
    test('vai de 30 dias atrás a 35 à frente e diz os meses que toca', () {
      final w = trainingAgendaWindow(_today);
      expect(w.firstKey, '2026-12-15');
      expect(w.lastKey, '2027-02-18');
      expect(w.months, ['2026-12', '2027-01', '2027-02']);
      expect(w.contains('2026-12-15'), isTrue);
      expect(w.contains('2026-12-14'), isFalse);
      expect(w.contains('2027-02-19'), isFalse);
    });

    test('pode tocar quatro meses (fevereiro inteiro no meio)', () {
      expect(trainingAgendaWindow('2027-03-01').months, [
        '2027-01',
        '2027-02',
        '2027-03',
        '2027-04',
      ]);
    });

    test('prende o dia na janela', () {
      final w = trainingAgendaWindow(_today);
      expect(w.clamp('2026-11-02'), '2026-12-15');
      expect(w.clamp('2027-03-02'), '2027-02-18');
      expect(w.clamp('2027-01-20'), '2027-01-20');
    });

    test('só entram treinos da janela e não cancelados', () {
      final list = trainingsInAgenda([
        _t('2026-12-01'),
        _t('2026-12-20'),
        _t('2027-01-20', state: TrainingState.canceled),
        _t('2027-03-20'),
      ], trainingAgendaWindow(_today));
      expect([for (final t in list) t.dateKey], ['2026-12-20']);
    });
  });

  group('grade e semana', () {
    test('começa na segunda e fecha semanas inteiras', () {
      final jan = trainingMonthGrid('2027-01');
      expect(jan, hasLength(5));
      expect(jan.first.first, '2026-12-28');
      expect(jan.first[4], '2027-01-01');
      expect(jan.last.last, '2027-01-31');
      expect(jan.every((w) => w.length == 7), isTrue);
    });

    test('fevereiro de 2027 cabe em 4 semanas; agosto de 2026 pede 6', () {
      expect(trainingMonthGrid('2027-02'), hasLength(4));
      expect(trainingMonthGrid('2026-08'), hasLength(6));
    });

    test('semana do dia atravessa a virada do mês', () {
      expect(trainingCalendarWeek('2026-12-31'), [
        '2026-12-28',
        '2026-12-29',
        '2026-12-30',
        '2026-12-31',
        '2027-01-01',
        '2027-01-02',
        '2027-01-03',
      ]);
    });

    test('soma e distância de dias', () {
      expect(agendaShiftDay('2027-02-27', 2), '2027-03-01');
      expect(agendaDaysBetween(_today, '2026-12-30'), -15);
      expect(agendaDaysBetween(_today, '2027-01-16'), 2);
    });

    test('rótulo da semana', () {
      expect(trainingWeekLabel('2027-01-14'), 'SEMANA 11 A 17');
      expect(trainingWeekLabel('2026-12-30'), '28 DEZ A 3 JAN');
    });
  });

  group('marcas e resumo', () {
    test('cada estado vira uma marca', () {
      TrainingAgendaMark m(TrainingState s) =>
          trainingAgendaMark(_t(_today, state: s));
      expect(m(TrainingState.present), TrainingAgendaMark.done);
      expect(m(TrainingState.done), TrainingAgendaMark.done);
      expect(m(TrainingState.absent), TrainingAgendaMark.absent);
      expect(m(TrainingState.excused), TrainingAgendaMark.excused);
      expect(m(TrainingState.scheduled), TrainingAgendaMark.ahead);
      expect(m(TrainingState.awaitingProfessor), TrainingAgendaMark.awaiting);
      expect(m(TrainingState.awaitingCenter), TrainingAgendaMark.awaiting);
    });

    test('resumo soma exatamente as marcas', () {
      final list = [
        _t('2027-01-04', state: TrainingState.present),
        _t('2027-01-05', state: TrainingState.done),
        _t('2027-01-07', state: TrainingState.absent),
        _t('2027-01-12', state: TrainingState.excused),
        _t('2027-01-14'),
        _t('2027-01-23', state: TrainingState.awaitingCenter),
      ];
      final s = trainingAgendaSummary(list);
      expect((s.done, s.absent, s.excused, s.ahead), (2, 1, 1, 2));
      expect(s.total, list.length);
      expect(trainingAgendaSummary(const []).total, 0);
    });
  });

  group('dia inicial do mês', () {
    final list = [
      _t('2026-12-29', state: TrainingState.present),
      _t('2026-12-30', source: TrainingSource.centerClass),
      _t('2027-01-20'),
      _t('2027-02-01'),
      _t('2027-02-02'),
    ];
    final window = trainingAgendaWindow(_today);
    String day(String month, [List<TrainingSession>? l]) =>
        trainingAgendaInitialDay(
          month,
          trainings: l ?? list,
          todayKey: _today,
          window: window,
        );

    test('mês de hoje abre em hoje', () => expect(day('2027-01'), _today));
    test('mês passado abre no último treino', () {
      expect(day('2026-12'), '2026-12-30');
    });
    test('mês futuro abre no primeiro treino', () {
      expect(day('2027-02'), '2027-02-01');
    });
    test('sem treino: a ponta do mês mais perto de hoje', () {
      expect(day('2026-12', const []), '2026-12-31');
      expect(day('2027-02', const []), '2027-02-01');
    });
  });

  group('próximo', () {
    test('pula o que já passou e a falta avisada', () {
      final list = [
        _t('2027-01-14', time: '07:00', state: TrainingState.present),
        _t('2027-01-14', state: TrainingState.excused),
        _t('2027-01-16'),
        _t('2027-01-18'),
      ];
      expect(
        nextTrainingAfterDay(list, '2027-01-11', _now)?.dateKey,
        '2027-01-16',
      );
      expect(
        nextTrainingAfterDay(list, '2027-01-16', _now)?.dateKey,
        '2027-01-18',
      );
      expect(nextTrainingAfterDay(list, '2027-01-18', _now), isNull);
    });
  });

  group('rótulos', () {
    test('título do dia', () {
      expect(trainingDayTitle(_today, _today), 'Hoje, quinta 14');
      expect(trainingDayTitle('2027-01-15', _today), 'Amanhã, sexta 15');
      expect(trainingDayTitle('2027-01-13', _today), 'Quarta 13');
      expect(trainingDayTitle('2027-01-16', _today), 'Sábado 16');
    });

    test('contagem e distância', () {
      expect(trainingDayCaption(2, _today, _today), '2 TREINOS');
      expect(
        trainingDayCaption(1, '2027-01-16', _today),
        '1 TREINO · EM 2 DIAS',
      );
      expect(trainingDayCaption(1, '2027-01-13', _today), '1 TREINO · ONTEM');
      expect(trainingDayCaption(0, '2026-12-30', _today), 'HÁ 15 DIAS');
      expect(trainingDayCaption(0, '2027-01-15', _today), '');
    });

    test('quanto falta', () {
      expect(trainingCountdown(_t(_today), _now), 'em 3 h 12');
      expect(trainingCountdown(_t(_today, time: '16:00'), _now), 'em 12 min');
      expect(trainingCountdown(_t(_today, time: '17:48'), _now), 'em 2 h');
      expect(trainingCountdown(_t(_today, time: '17:50'), _now), 'em 2 h 02');
      expect(trainingCountdown(_t(_today, time: '15:30'), _now), 'agora');
      expect(
        trainingCountdown(_t('2027-01-15', time: '18:00'), _now),
        'amanhã',
      );
      expect(trainingCountdown(_t('2027-01-16'), _now), 'em 2 dias');
    });

    test('particular leva o nome do professor', () {
      expect(
        trainingAgendaTitle(
          _t(
            _today,
            source: TrainingSource.privateLesson,
            title: 'Particular',
            professor: 'Paula Menezes',
          ),
        ),
        'Particular com Paula',
      );
      expect(trainingAgendaTitle(_t(_today)), 'Turma Intermediário B');
    });

    test('célula falada', () {
      final list = [
        _t(_today, time: '07:00', state: TrainingState.present),
        _t(_today),
      ];
      expect(
        trainingDaySpoken(_today, _today, list),
        'quinta 14, hoje, 2 treinos, 1 feito, 1 pela frente',
      );
      expect(
        trainingDaySpoken('2027-01-15', _today, const []),
        'sexta 15, livre',
      );
      expect(
        trainingDaySpoken('2027-01-07', _today, [
          _t('2027-01-07', state: TrainingState.absent),
        ]),
        'quinta 7, 1 treino, 1 falta',
      );
      expect(
        trainingDaySpoken('2027-01-23', _today, [
          _t('2027-01-23', state: TrainingState.awaitingCenter),
        ]),
        'sábado 23, 1 treino, 1 aguardando confirmação',
      );
    });

    test('fim só quando a fonte diz', () {
      const trial = CenterTrial(
        bookingId: 'b',
        centerId: 'c',
        centerName: 'CT Maré Alta',
        sessionId: 's',
        className: 'Aula experimental',
        date: '2027-01-23',
        startTime: '16:00',
      );
      expect(trainingEndLabel(trainingFromCenterTrial(trial, _now)!), isNull);
      final lesson = PrivateLesson(
        id: 'p',
        professorUid: 'pm',
        professorName: 'Paula Menezes',
        athleteId: 'me',
        athleteName: 'Eu',
        startAt: DateTime.utc(2027, 1, 18, 10),
        endAt: DateTime.utc(2027, 1, 18, 11),
        durationMin: 60,
        status: PrivateLessonStatus.confirmed,
      );
      expect(
        trainingEndLabel(trainingFromPrivateLesson(lesson, _now)),
        '08:00',
      );
      const semFim = ClassAgendaEntry(
        sessionId: 's',
        arenaId: 'a',
        arenaName: 'Arena',
        classId: 'c',
        className: 'Turma',
        teacherName: '',
        courtName: '',
        date: '2027-01-19',
        startTime: '19:00',
        endTime: '',
        startAt: null,
        status: 'scheduled',
        role: 'student',
        kind: 'regular',
      );
      expect(trainingEndLabel(trainingFromClass(semFim, _now)!), isNull);
    });
  });

  test('aula do centro além do que o servidor manda', () {
    expect(centerAgendaMayBeMissing('2027-02-04', _today), isFalse);
    expect(centerAgendaMayBeMissing('2027-02-05', _today), isTrue);
  });
}
