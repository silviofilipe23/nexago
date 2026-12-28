import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/class_review.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';

/// A aula do desenho aprovado: segunda, 28/12/2026, 19:00–20:30 em São Paulo.

DateTime _sp(int day, int hour, int minute) =>
    DateTime.utc(2026, 12, day, hour + 3, minute);

/// Antes: 15:12, o aviso ainda gera crédito.
final ticketBefore = _sp(28, 15, 12);

/// 17:30: passou o prazo do crédito e o check-in ainda não abriu.
final ticketLateNotice = _sp(28, 17, 30);

/// Check-in aberto, faltam 36 min.
final ticketCheckIn = _sp(28, 18, 24);

/// A aula já começou e ainda não acabou.
final ticketOngoing = _sp(28, 19, 20);

/// Acabou há 35 min.
final ticketAfter = _sp(28, 21, 5);

final ticketTwoDaysBefore = _sp(26, 15, 12);

ClassAgendaEntry ticketEntry({
  String sessionId = 's-2812',
  String? rsvp,
  String? mark,
  bool checkedIn = false,
  String status = 'scheduled',
  String role = 'student',
  String kind = 'regular',
  String classType = 'turma',
  String? sport = 'VOLEI_PRAIA',
  String className = 'Vôlei Intermediário A',
  String teacherName = 'Bruno Lima',
  String arenaName = 'Arena CFC',
  String courtName = 'Quadra 2',
  String date = '2026-12-28',
}) => ClassAgendaEntry(
  sessionId: sessionId,
  arenaId: 'a1',
  arenaName: arenaName,
  classId: 'c1',
  className: className,
  teacherName: teacherName,
  courtName: courtName,
  date: date,
  startTime: '19:00',
  endTime: '20:30',
  startAt: null,
  status: status,
  role: role,
  kind: kind,
  myMark: mark,
  myRsvp: rsvp,
  checkedIn: checkedIn,
  classType: classType,
  sport: sport,
  makeupNoticeHours: 2,
);

const ticketFocus = 'Manchete com os braços firmes, sem balançar.';

const ticketHomework = LessonHomework(
  name: 'Manchete na parede',
  detail: '20 repetições sem deixar cair.',
);

LessonPlanView ticketPlan({
  String? focus = ticketFocus,
  bool visible = true,
  bool feedback = false,
  LessonHomework? homework = ticketHomework,
}) => LessonPlanView(
  id: 'plano-1',
  planId: 'prof_session_s-2812',
  professorName: 'Bruno Lima',
  lessonTitle: 'Saque e recepção',
  date: '2026-12-28',
  startTime: '19:00',
  endTime: '20:30',
  objective: 'Sacar com direção e receber parado, de frente para a bola.',
  durationMin: 90,
  myFocus: focus,
  planVisible: visible,
  blocks: const [
    LessonPlanViewBlock(
      name: 'Aquecimento com bola',
      category: LessonPlanCategory.fisico,
      minutes: 15,
    ),
    LessonPlanViewBlock(
      name: 'Saque por baixo e por cima',
      category: LessonPlanCategory.saque,
      minutes: 25,
      note: 'Mirar nos cones do fundo.',
    ),
    LessonPlanViewBlock(
      name: 'Recepção em dupla',
      category: LessonPlanCategory.devolucao,
      minutes: 25,
    ),
    LessonPlanViewBlock(
      name: 'Jogo 2 contra 2',
      category: LessonPlanCategory.jogo,
      minutes: 25,
    ),
  ],
  feedback: feedback
      ? LessonViewFeedback(
          text:
              'Boa evolução no saque por cima. Na recepção, chegue antes na '
              'bola e pare os pés.',
          homework: homework,
          sentAt: ticketAfter.subtract(const Duration(minutes: 20)),
        )
      : null,
);

const ticketCredit = ClassMakeupCredit(
  creditId: 'cr1',
  arenaId: 'a1',
  arenaName: 'Arena CFC',
  classId: 'c1',
  className: 'Vôlei Intermediário A',
  level: 'intermediario',
  sourceDate: '2026-12-28',
  expiresOn: '2027-01-27',
);

/// A avaliação que o atleta já mandou desta aula.
final ticketReview = ClassReview.fromMap('r1', const {
  'key': 'a_s-2812',
  'origin': 'arena',
  'date': '2026-12-28',
});
