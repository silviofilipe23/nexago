import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';

/// Os dados do desenho aprovado ("Turmas"): segunda, 28/12/2026.
const makeupToday = '2026-12-28';

const makeupCredit = ClassMakeupCredit(
  creditId: 'cr1',
  arenaId: 'a1',
  arenaName: 'Arena CFC',
  classId: 'c1',
  className: 'Vôlei Intermediário A',
  level: 'intermediario',
  sourceDate: '2026-12-28',
  expiresOn: '2027-01-27',
);

/// O que vence antes; vem primeiro.
const makeupEarlierCredit = ClassMakeupCredit(
  creditId: 'cr0',
  arenaId: 'a1',
  arenaName: 'Arena CFC',
  classId: 'c1',
  className: 'Vôlei Intermediário A',
  level: 'intermediario',
  sourceDate: '2026-12-16',
  expiresOn: '2027-01-15',
);

typedef _Class = ({
  String name,
  String teacher,
  String court,
  String start,
  String end,
  bool same,
});

const Map<String, _Class> _classes = {
  'c5': (
    name: 'Vôlei Livre',
    teacher: 'Rafael Costa',
    court: 'Quadra 3',
    start: '20:30',
    end: '22:00',
    same: false,
  ),
  'c2': (
    name: 'Vôlei Intermediário B',
    teacher: 'Bruno Lima',
    court: 'Quadra 1',
    start: '19:00',
    end: '20:30',
    same: true,
  ),
  'c3': (
    name: 'Vôlei Intermediário C',
    teacher: 'Carla Nunes',
    court: 'Quadra 2',
    start: '07:00',
    end: '08:30',
    same: false,
  ),
  'c4': (
    name: 'Vôlei Intermediário Sábado',
    teacher: 'Bruno Lima',
    court: 'Quadra 2',
    start: '09:00',
    end: '10:30',
    same: true,
  ),
};

const _spots = [
  ('2026-12-28', 'c5', 3),
  ('2026-12-29', 'c2', 0),
  ('2026-12-30', 'c3', 1),
  ('2027-01-02', 'c4', 2),
  ('2027-01-04', 'c5', 4),
  ('2027-01-05', 'c2', 0),
  ('2027-01-06', 'c3', 2),
  ('2027-01-07', 'c2', 1),
  ('2027-01-08', 'c3', 3),
  ('2027-01-09', 'c4', 0),
  ('2027-01-11', 'c5', 4),
  ('2027-01-12', 'c2', 2),
  ('2027-01-13', 'c3', 2),
  ('2027-01-14', 'c2', 2),
  ('2027-01-15', 'c3', 4),
  ('2027-01-16', 'c4', 3),
  ('2027-01-18', 'c5', 5),
  ('2027-01-19', 'c2', 2),
  ('2027-01-20', 'c3', 3),
  ('2027-01-21', 'c2', 3),
  ('2027-01-22', 'c3', 4),
  ('2027-01-23', 'c4', 3),
  ('2027-01-25', 'c5', 5),
  ('2027-01-26', 'c2', 3),
  ('2027-01-27', 'c3', 4),
];

/// As aulas soltas, em ordem de data, como o servidor devolve.
final List<ClassMakeupOption> makeupOptions = [
  for (final (date, id, spots) in _spots) makeupOption(id, date, spots: spots),
];

ClassMakeupOption makeupOption(
  String classId,
  String date, {
  int spots = 2,
  String? start,
  String? end,
  String? className,
  String? teacher,
  String? court,
  bool? same,
}) {
  final base = _classes[classId] ?? _classes['c4']!;
  return ClassMakeupOption(
    sessionId: '$classId-$date',
    classId: classId,
    className: className ?? base.name,
    teacherName: teacher ?? base.teacher,
    courtName: court ?? base.court,
    date: date,
    startTime: start ?? base.start,
    endTime: end ?? base.end,
    spotsLeft: spots,
    full: spots == 0,
    sameTeacher: same ?? base.same,
  );
}

ClassMakeupOption makeupLesson(String sessionId) =>
    makeupOptions.firstWhere((o) => o.sessionId == sessionId);
