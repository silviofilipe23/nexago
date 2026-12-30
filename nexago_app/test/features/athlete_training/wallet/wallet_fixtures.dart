import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';

/// O exemplo do desenho aprovado: segunda, 28/12/2026, em São Paulo.

DateTime _sp(int hour, int minute) =>
    DateTime.utc(2026, 12, 28, hour + 3, minute);

final walletNow = _sp(15, 12);
final walletCheckInNow = _sp(18, 24);

ClassAgendaEntry walletClass(
  String date, {
  String? id,
  String? rsvp,
  String? mark,
  String status = 'scheduled',
  String kind = 'regular',
  String classId = 'cA',
  String name = 'Vôlei Intermediário A',
  String teacher = 'Bruno Lima',
  String arena = 'Arena CFC',
  String court = 'Quadra 1',
  String start = '19:00',
  String end = '20:30',
}) => ClassAgendaEntry(
  sessionId: id ?? 'a-$date',
  arenaId: 'a1',
  arenaName: arena,
  classId: classId,
  className: name,
  teacherName: teacher,
  courtName: court,
  date: date,
  startTime: start,
  endTime: end,
  startAt: null,
  status: status,
  role: 'student',
  kind: kind,
  myMark: mark,
  myRsvp: rsvp,
  classType: 'turma',
  sport: 'VOLEI_PRAIA',
  makeupNoticeHours: 2,
);

PrivateLesson walletPrivate(
  DateTime start, {
  PrivateLessonStatus status = PrivateLessonStatus.confirmed,
}) => PrivateLesson(
  id: 'p-${start.toIso8601String().substring(0, 10)}',
  professorUid: 'pv',
  professorName: 'Paula Viana',
  athleteId: 'me',
  athleteName: 'Eu',
  startAt: start,
  endAt: start.add(const Duration(hours: 1)),
  durationMin: 60,
  status: status,
);

CenterSession _center(String date, {String? mark, bool changed = false}) =>
    CenterSession(
      sessionId: 'c-$date',
      classId: 'cC',
      className: 'Beach Tennis Intermediário',
      date: date,
      startTime: '09:00',
      durationMin: 90,
      coachName: 'Renato Dias',
      locationName: changed ? 'Arena Parque' : 'Clube do Lago',
      courtName: changed ? 'Quadra 2' : 'Quadra 3',
      locationChanged: changed,
      myMark: mark,
    );

const walletCredit = ClassMakeupCredit(
  creditId: 'cr1',
  arenaId: 'a1',
  arenaName: 'Arena CFC',
  classId: 'cA',
  className: 'Vôlei Intermediário A',
  level: 'intermediario',
  sourceDate: '2027-01-04',
  expiresOn: '2027-02-03',
);

List<ClassAgendaEntry> walletUpcomingClasses() => [
  walletClass('2026-12-28'),
  walletClass('2026-12-30', rsvp: 'going'),
  walletClass('2027-01-04', rsvp: 'not_going', mark: 'excused'),
  walletClass(
    '2027-01-05',
    kind: 'makeup',
    classId: 'cB',
    name: 'Vôlei Intermediário B',
  ),
  for (final date in [
    '2027-01-06', '2027-01-11', '2027-01-13', '2027-01-18', //
    '2027-01-20', '2027-01-25', '2027-01-27', '2027-02-01',
  ])
    walletClass(date),
];

List<PrivateLesson> walletPrivates() => [
  for (final (month, day) in [(11, 17), (12, 8), (12, 15)])
    walletPrivate(DateTime.utc(2026, month, day, 10)),
  walletPrivate(
    DateTime.utc(2026, 12, 29, 10),
    status: PrivateLessonStatus.pending,
  ),
  walletPrivate(DateTime.utc(2027, 1, 12, 10)),
];

TrainingCenterLink walletCenter() => TrainingCenterLink(
  centerId: 'ct1',
  name: 'CT Areia Viva',
  sessions: [
    for (final date in ['2026-12-05', '2026-12-12', '2026-12-19'])
      _center(date, mark: 'present'),
    _center('2027-01-02', changed: true),
    for (final date in ['2027-01-09', '2027-01-16', '2027-01-23', '2027-01-30'])
      _center(date),
  ],
);

const _marks = {
  '2026-07-15': 'absent',
  '2026-07-29': 'excused',
  '2026-08-26': 'excused',
  '2026-09-21': 'absent',
  '2026-10-14': 'excused',
  '2026-11-11': 'excused',
  '2026-11-25': 'absent',
  '2026-12-09': 'excused',
  '2026-12-16': 'absent',
};
const _canceled = {'2026-08-12', '2026-09-07', '2026-10-12', '2026-11-02'};

/// Turma às segundas e quartas, de 1º de julho a 23 de dezembro.
List<ClassAgendaEntry> walletHistory() {
  final end = DateTime.utc(2026, 12, 23);
  return [
    for (
      var d = DateTime.utc(2026, 7);
      !d.isAfter(end);
      d = d.add(const Duration(days: 1))
    )
      if (d.weekday == DateTime.monday || d.weekday == DateTime.wednesday)
        if (d.toIso8601String().substring(0, 10) case final key)
          walletClass(
            key,
            mark: _canceled.contains(key) ? null : _marks[key] ?? 'present',
            status: _canceled.contains(key) ? 'canceled' : 'completed',
          ),
  ];
}
