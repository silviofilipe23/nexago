import '../../../core/time/nexago_event_timezone.dart';
import '../../arena/domain/aulas/arena_class_logic.dart'
    show arenaClassDayHeading, arenaClassWeekdayShort;
import '../../professor_mode/domain/professor_availability.dart';
import 'messages.dart';

/// Regras da caixa e da conversa do atleta ("Roda"): agrupamento por
/// contexto, nome e papel de cada conversa e a particular ligada a ela.
/// Tudo sai do que o cliente já carrega; nada aqui fala com o servidor.

// ── grupos da caixa ──────────────────────────────────────────────────────

/// Blocos da lista, na ordem em que aparecem.
enum InboxSection { professors, classes, places, closed }

InboxSection inboxSectionOf(Conversation c) {
  if (c.closed) return InboxSection.closed;
  return switch (c.kind) {
    ConversationKind.direct ||
    ConversationKind.center => InboxSection.professors,
    ConversationKind.classGroup => InboxSection.classes,
    ConversationKind.arena ||
    ConversationKind.centerDesk ||
    ConversationKind.arenaStudent => InboxSection.places,
  };
}

String inboxSectionLabel(InboxSection section, int count) => switch (section) {
      InboxSection.professors => 'Professores',
      InboxSection.classes => 'Turmas',
      InboxSection.places => 'Arena e centro',
      InboxSection.closed => count == 1 ? 'Encerrada' : 'Encerradas',
    };

/// Só os grupos com conversa; dentro de cada um, a mais recente primeiro.
List<({InboxSection section, List<Conversation> items})> groupInbox(
  List<Conversation> list,
) {
  final sorted = sortInbox(list);
  return [
    for (final section in InboxSection.values)
      if (sorted.any((c) => inboxSectionOf(c) == section))
        (
          section: section,
          items: [
            for (final c in sorted)
              if (inboxSectionOf(c) == section) c,
          ],
        ),
  ];
}

/// Quem está na roda: as conversas abertas, na ordem da caixa. As encerradas
/// ficam só na lista; a roda é circular, e a última encostaria na primeira.
List<Conversation> wheelOrder(List<Conversation> list) => [
      for (final c in sortInbox(list))
        if (!c.closed) c,
    ];

// ── nome e papel ─────────────────────────────────────────────────────────

/// Título em duas partes: "Intermediário" + "Ter e Qui 19h". Nas Aulas da
/// arena, a arena vem primeiro e quem escreve por ela fica de apoio.
({String name, String detail}) conversationNameParts(
  Conversation c,
  String viewerUid,
) {
  final title = c.titleFor(viewerUid);
  final at = title.indexOf(' · ');
  if (at <= 0) return (name: title, detail: '');
  final head = title.substring(0, at), tail = title.substring(at + 3);
  return c.isArenaStudent && viewerUid != c.professorUid
      ? (name: tail, detail: head)
      : (name: head, detail: tail);
}

/// Quem está do outro lado, em uma linha.
String conversationRole(Conversation c, String viewerUid) => switch (c.kind) {
      ConversationKind.direct =>
        viewerUid == c.professorUid ? 'Aluno' : 'Professor',
      ConversationKind.classGroup =>
        '${c.studentCount} aluno${c.studentCount == 1 ? '' : 's'}',
      ConversationKind.arena => c.viewedByArenaStaff(viewerUid)
          ? 'Canal com o professor'
          : 'Canal com a arena',
      ConversationKind.center =>
        viewerUid == c.professorUid ? 'Aluno' : 'Equipe do centro',
      ConversationKind.centerDesk => c.centerStaffSide(viewerUid)
          ? 'Aluno'
          : 'Recepção e gestão do centro',
      ConversationKind.arenaStudent =>
        viewerUid == c.professorUid ? 'Aluno' : 'Aulas da arena',
    };

/// Linha embaixo do nome: "Ter e Qui 19h · 8 alunos · Arena Beira-Mar".
String conversationSubtitle(
  Conversation c,
  String viewerUid, {
  bool withArena = true,
}) =>
    [
      if (conversationNameParts(c, viewerUid).detail case final d
          when d.isNotEmpty)
        d,
      conversationRole(c, viewerUid),
      if (c.isGroup && withArena) ?c.arenaName,
      if (c.closed) 'encerrada',
    ].join(' · ');

final _placePrefix = RegExp(r'^(Gestão\s+)?(Arena|CT|Gestão)\s+(?=\S)');

/// Nome curto dos vizinhos da roda: "Bruno", "Beira-Mar", "Intermediário".
String conversationShortName(Conversation c, String viewerUid) {
  final name = conversationNameParts(c, viewerUid).name;
  return switch (c.kind) {
    ConversationKind.arena ||
    ConversationKind.centerDesk ||
    ConversationKind.arenaStudent => name.replaceFirst(_placePrefix, ''),
    ConversationKind.classGroup => name,
    _ => firstName(name),
  };
}

/// Iniciais do disco: "BA", e "IN" quando é uma palavra só.
String conversationInitials(String name) {
  final words = [
    for (final w in name.trim().split(RegExp(r'\s+')))
      if (w.isNotEmpty) w,
  ];
  if (words.isEmpty) return '?';
  if (words.length == 1) {
    return String.fromCharCodes(words.first.runes.take(2)).toUpperCase();
  }
  return String.fromCharCodes([words.first.runes.first, words.last.runes.first])
      .toUpperCase();
}

// ── particular ligada à conversa ─────────────────────────────────────────

/// Particulares do aluno com este professor que ainda dão para remarcar,
/// mais cedo primeiro. Só a conversa direta tem particular.
List<PrivateLesson> conversationLessons(
  Conversation c,
  List<PrivateLesson> lessons,
  DateTime now,
) {
  if (c.kind != ConversationKind.direct || c.closed) return const [];
  return [
    for (final l in lessons)
      if (l.professorUid == c.professorUid && l.canRescheduleAt(now)) l,
  ]..sort((a, b) => a.startAt.compareTo(b.startAt));
}

/// A particular com pedido de remarcação esperando resposta.
PrivateLesson? pendingRescheduleLesson(List<PrivateLesson> lessons) {
  for (final l in lessons) {
    if (l.pendingReschedule != null) return l;
  }
  return null;
}

enum LessonStripState {
  /// Confirmada, sem mudança.
  upcoming,

  /// O professor ainda não confirmou a aula.
  unconfirmed,

  /// Pedido de remarcação esperando resposta.
  changeRequested,

  /// O horário atual veio de uma remarcação aceita.
  rescheduled,
}

/// Particular da faixa do topo: a que tem mudança pedida ou, sem nenhuma, a
/// próxima.
({PrivateLesson lesson, LessonStripState state})? lessonStrip(
  List<PrivateLesson> lessons,
) {
  if (lessons.isEmpty) return null;
  final lesson = pendingRescheduleLesson(lessons) ?? lessons.first;
  final r = lesson.reschedule;
  return (
    lesson: lesson,
    state: lesson.pendingReschedule != null
        ? LessonStripState.changeRequested
        : lesson.status == PrivateLessonStatus.pending
            ? LessonStripState.unconfirmed
            : r != null &&
                    r.status == LessonRescheduleStatus.accepted &&
                    r.startAt.isAtSameMomentAs(lesson.startAt)
                ? LessonStripState.rescheduled
                : LessonStripState.upcoming,
  );
}

// ── horários ─────────────────────────────────────────────────────────────

/// "Sáb, 14 mar" (parede SP).
String lessonDayLabel(DateTime at) =>
    _sentence(arenaClassDayHeading(toNexagoEventLocal(at)));

/// "Sáb, 14 mar · 09:00".
String lessonDateTimeLabel(DateTime at) =>
    '${lessonDayLabel(at)} · ${messageTimeLabel(at)}';

/// Os dois horários da remarcação, curtos: "Sáb 09:00" e "Dom 10:00". No
/// mesmo dia da semana em datas diferentes, o número do dia entra nos dois.
({String from, String to}) rescheduleShortLabels(DateTime from, DateTime to) {
  final a = toNexagoEventLocal(from), b = toNexagoEventLocal(to);
  final ambiguous = a.weekday == b.weekday && nexagoEventDayKey(from) !=
      nexagoEventDayKey(to);
  String label(DateTime at, DateTime wall) => [
        arenaClassWeekdayShort(wall.weekday),
        if (ambiguous) '${wall.day}',
        messageTimeLabel(at),
      ].join(' ');
  return (from: label(from, a), to: label(to, b));
}

/// Separador de dia em caixa normal: "Hoje", "Ter, 20 out".
String messageDaySentence(DateTime at, DateTime now) =>
    _sentence(messageDayLabel(at, now));

String _sentence(String upper) => upper.isEmpty
    ? upper
    : '${upper[0]}${upper.substring(1).toLowerCase()}';
