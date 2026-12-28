import 'package:intl/intl.dart';

import '../../../../core/time/nexago_event_timezone.dart';
import '../../../arena/domain/aulas/arena_class.dart';
import '../../../arenas/domain/arena_booking_labels.dart';
import '../../../athlete_training/domain/athlete_training.dart';
import '../../../athlete_training/domain/class_presence.dart';
import '../../../athlete_training/domain/class_review.dart';
import '../../../professor_mode/domain/professor_lesson_plans.dart';
import 'athlete_agenda_logic.dart';
import 'class_agenda_entry.dart';
import 'class_story.dart';
import 'class_ticket_models.dart';

export 'class_ticket_models.dart';

/// O que o Ingresso mostra em [now]. As regras de presença, crédito,
/// check-in, avaliação e story são as das outras telas (`class_presence`,
/// `class_review`, `class_story`); aqui só se escolhe o que cabe no bilhete.
///
/// [reviews] `null` = ainda carregando: não convida a avaliar.
ClassTicket buildClassTicket(
  ClassAgendaEntry entry, {
  required DateTime now,
  LessonPlanView? plan,
  Iterable<ClassMakeupCredit> credits = const [],
  Iterable<ClassReview>? reviews,
}) {
  final training = trainingFromClass(entry, now);
  final isOver = training != null && !training.endAt.isAfter(now);
  final showsStory = isOver && isClassStoryShareable(entry, now);
  final stub = _stubOf(entry, training, now, credits, showsStory: showsStory);
  final attendance = classTicketAttendance(entry);
  final band = _bandOf(entry, training, now, isOver: isOver);
  final typeLabel = training == null
      ? ArenaClassTypeX.fromId(entry.classType).label
      : trainingTypeLabel(training);
  final forStudent = training != null && !entry.isCanceled;
  return ClassTicket(
    entry: entry,
    tone: _toneOf(entry, training, now),
    band: band,
    dateLabel: formatTicketDateCompact(entry.date).replaceAll('•', '·'),
    typeLabel: typeLabel,
    spoken: _spoken(entry, band: band, typeLabel: typeLabel),
    attendance: _stubSays(stub, attendance) ? null : attendance,
    stub: stub,
    back: forStudent && plan != null ? _backOf(plan, entry, now) : null,
    stamped: forStudent && entry.myMark == 'present',
    showsShortcuts: forStudent && !isOver,
    showsStory: showsStory,
    reviewKey: training == null || reviews == null
        ? null
        : pendingClassReviews([training], reviews, now).firstOrNull?.key,
  );
}

/// Como está a chamada desta aula.
String classTicketAttendance(ClassAgendaEntry e) {
  if (e.isCanceled) return 'Aula cancelada pela arena';
  return switch (e.myMark) {
    'present' => 'Presença confirmada na chamada',
    'absent' => 'Falta na chamada',
    'excused' => 'Falta justificada',
    _ => 'Chamada ainda não feita',
  };
}

bool _stubSays(ClassTicketStub stub, String attendance) => switch (stub) {
  TicketStubCanceled(:final title) ||
  TicketStubInfo(:final title) ||
  TicketStubAway(:final title) => title == attendance,
  _ => false,
};

// ── faixa ────────────────────────────────────────────────────────────────

/// Fez check-in e a chamada não o desmentiu.
bool _checkInStands(ClassAgendaEntry e) => e.checkedIn && e.myMark != 'absent';

String _bandOf(
  ClassAgendaEntry e,
  TrainingSession? t,
  DateTime now, {
  required bool isOver,
}) {
  if (t == null) return classAgendaStatusLabel(e);
  if (t.isCanceled) return trainingStateLabel(t);
  if (_checkInStands(e)) return 'CHECK-IN FEITO';
  if (e.myMark == 'present' && isOver) return 'AULA CONCLUÍDA';
  if (e.myMark == 'absent') return trainingStateLabel(t);
  return switch (trainingPresenceStatus(t, now)) {
    TrainingPresenceStatus.checkIn => 'CHECK-IN ABERTO',
    TrainingPresenceStatus.notGoing => 'AVISOU QUE NÃO VAI',
    _ => trainingStateLabel(t),
  };
}

ClassTicketTone _toneOf(ClassAgendaEntry e, TrainingSession? t, DateTime now) {
  if (e.isCanceled) return ClassTicketTone.canceled;
  if (t == null) return ClassTicketTone.neutral;
  if (e.myMark == 'absent') return ClassTicketTone.away;
  if (e.checkedIn || e.myMark == 'present') return ClassTicketTone.confirmed;
  if (trainingCanCheckIn(t, now)) return ClassTicketTone.checkIn;
  return switch (t.state) {
    TrainingState.excused => ClassTicketTone.away,
    TrainingState.done => ClassTicketTone.neutral,
    _ when e.myRsvp == 'going' => ClassTicketTone.confirmed,
    _ => ClassTicketTone.waiting,
  };
}

// ── canhoto ──────────────────────────────────────────────────────────────

ClassTicketStub _stubOf(
  ClassAgendaEntry e,
  TrainingSession? t,
  DateTime now,
  Iterable<ClassMakeupCredit> credits, {
  required bool showsStory,
}) {
  final attendance = classTicketAttendance(e);
  if (e.isCanceled) return TicketStubCanceled(title: attendance);
  if (showsStory) return const TicketStubNumbers();
  if (t == null || e.myMark == 'absent') {
    return TicketStubInfo(title: attendance);
  }
  return switch (trainingPresenceStatus(t, now)) {
    TrainingPresenceStatus.checkedIn => TicketStubInfo(
      title: 'Check-in feito',
      note: _startLabel(t, now),
      isPositive: true,
    ),
    TrainingPresenceStatus.checkIn => _checkInStub(t, now),
    TrainingPresenceStatus.going => TicketStubGoing(
      checkInOpens: _checkInOpens(t, now),
      hint: _hintOf(t, now, 'Não vai mais?'),
    ),
    TrainingPresenceStatus.awaiting => TicketStubAsk(
      hint: _hintOf(t, now, 'Não vai?'),
    ),
    TrainingPresenceStatus.notGoing => _awayStub(e, t, credits),
    null => _settledStub(e, t, credits),
  };
}

TicketStubCheckIn _checkInStub(TrainingSession t, DateTime now) {
  final rsvp = trainingRsvp(t);
  return TicketStubCheckIn(
    title: _startLabel(t, now),
    note: switch (rsvp) {
      ClassRsvp.going => 'Presença confirmada',
      ClassRsvp.notGoing => 'Você avisou que não vai',
      null => 'Check-in até ${wallClockLabel(t.endAt)}',
    },
    isConfirmed: rsvp == ClassRsvp.going,
    canDecline: trainingCanRespond(t, now) && rsvp != ClassRsvp.notGoing,
  );
}

TicketStubAway _awayStub(
  ClassAgendaEntry e,
  TrainingSession t,
  Iterable<ClassMakeupCredit> credits,
) {
  final credit = creditForTraining(credits, t);
  // Quem avisa a tempo fica com a falta justificada na hora: sem ela, o aviso
  // foi tarde. A tempo e sem crédito é limite do plano ou regra da arena.
  final isExtra = t.isMakeup || t.isTrial;
  final isLate = credit == null && !isExtra && e.myMark != 'excused';
  return TicketStubAway(
    title: 'Você avisou que não vai',
    note: credit != null
        ? _creditNote
        : isLate
        ? _noCreditNote
        : 'O professor foi avisado',
    creditId: credit?.creditId,
    canReturn: true,
    isLate: isLate,
  );
}

/// Já não dá para responder: falta justificada (com o crédito que sobrou),
/// presença ou aula sem chamada.
ClassTicketStub _settledStub(
  ClassAgendaEntry e,
  TrainingSession t,
  Iterable<ClassMakeupCredit> credits,
) {
  final attendance = classTicketAttendance(e);
  final credit = e.myMark == 'excused' ? creditForTraining(credits, t) : null;
  if (credit == null) {
    return TicketStubInfo(title: attendance, isPositive: e.myMark == 'present');
  }
  return TicketStubAway(
    title: attendance,
    note: _creditNote,
    creditId: credit.creditId,
    canReturn: false,
  );
}

const _creditNote = '+1 crédito de reposição';
const _noCreditNote = 'Em cima da hora não gera crédito';

ClassTicketHint _hintOf(TrainingSession t, DateTime now, String question) {
  if (t.isMakeup) {
    return ClassTicketHint(
      lead: '$question Avise e o crédito volta',
      strong: 'para usar em outro horário',
      isCredit: true,
    );
  }
  if (t.isTrial) return ClassTicketHint(lead: '$question Avise o professor');
  if (!trainingNoticeGivesCredit(t, now)) {
    return ClassTicketHint(
      lead: '$question Avise o professor',
      strong: _noCreditNote,
    );
  }
  final limit = t.startAt.subtract(Duration(hours: trainingNoticeHours(t)));
  return ClassTicketHint(
    lead: '$question Avise até ${_momentLabel(limit, now)} e ganhe',
    strong: '1 crédito de reposição',
    isCredit: true,
  );
}

// ── tempo ────────────────────────────────────────────────────────────────

String _startLabel(TrainingSession t, DateTime now) {
  if (!t.startAt.isAfter(now)) return 'Aula começou às ${t.startTime}';
  final minutes = trainingMinutesToStart(t, now);
  return minutes < 1 ? 'Aula começa agora' : 'Aula começa em $minutes min';
}

String _checkInOpens(TrainingSession t, DateTime now) {
  final opens = _momentLabel(t.startAt.subtract(kCheckInOpensBefore), now);
  return opens.contains('às')
      ? 'Check-in abre $opens'
      : 'Check-in abre às $opens';
}

/// "17:00" hoje, "amanhã às 17:00" ou "seg 28 às 17:00".
String _momentLabel(DateTime instant, DateTime now) {
  final day = trainingRelativeDay(
    nexagoEventDayKey(instant),
    nexagoEventDayKey(now),
  );
  final time = wallClockLabel(instant);
  return day == 'Hoje' ? time : '${day.toLowerCase()} às $time';
}

// ── verso ────────────────────────────────────────────────────────────────

ClassTicketBack? _backOf(LessonPlanView v, ClassAgendaEntry e, DateTime now) {
  final feedback = v.feedback;
  if (feedback != null) return _feedbackBack(v, feedback, e, now);
  if (!v.planVisible) return null;
  final focus = v.myFocus;
  return ClassTicketBack(
    view: v,
    cornerLabel: 'VER PLANO',
    peekLabel: focus == null ? 'PLANO DA AULA' : 'SEU FOCO',
    peekText: focus ?? (v.objective.isEmpty ? v.lessonTitle : v.objective),
    openLabel: 'Ver plano da aula',
  );
}

ClassTicketBack _feedbackBack(
  LessonPlanView v,
  LessonViewFeedback feedback,
  ClassAgendaEntry e,
  DateTime now,
) {
  final sentAt = feedback.sentAt;
  final ago = sentAt == null ? null : lessonRelativeAgo(sentAt, now);
  final professor = trainingFirstName(e.teacherName);
  return ClassTicketBack(
    view: v,
    cornerLabel: 'VER FEEDBACK',
    peekLabel: ago == null ? 'FEEDBACK' : 'FEEDBACK · ${ago.toUpperCase()}',
    peekText: [
      professor.isEmpty
          ? 'Veja o feedback da aula'
          : 'Veja o feedback de $professor',
      if (feedback.homework != null) 'e a tarefa para casa',
    ].join(' '),
    openLabel: v.planVisible ? 'Ver plano da aula' : 'Ver feedback da aula',
    feedbackAgo: ago,
  );
}

// ── leitura de tela ──────────────────────────────────────────────────────

String _spoken(
  ClassAgendaEntry e, {
  required String band,
  required String typeLabel,
}) {
  final day = parseBookingDateOnly(e.date);
  final teacher = e.teacherName.trim();
  final details = [
    e.className,
    typeLabel,
    if (day != null) DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(day),
    [e.startTime, e.endTime].where((s) => s.isNotEmpty).join(' às '),
    e.arenaName,
    e.courtName,
    if (teacher.isNotEmpty) 'professor $teacher',
  ].where((s) => s.trim().isNotEmpty).join(', ');
  return 'Ingresso da aula. $band. $details';
}
