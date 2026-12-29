import '../athlete_inbox_notification.dart';
import '../athlete_notifications_logic.dart';
import 'notification_triage.dart';
import 'notification_triage_rules.dart';
import 'notification_triage_session.dart';

/// A partir de quantas novidades o mesmo torneio vira pilha.
const int kTriagePileMinimum = 3;

const String kTriagePileFallbackTitle = 'Seu torneio';

/// Monta a tela a partir do inbox, da hora e do que o atleta fez nela.
///
/// [tournamentName] só é chamado para torneio que virou pilha.
NotificationTriage buildNotificationTriage({
  required List<AthleteInboxNotification> items,
  required DateTime now,
  required NotificationTriageSession session,
  String? Function(String tournamentId)? tournamentName,
}) {
  final newest = [...items]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final visible = [
    for (final n in newest)
      if (!n.dismissed && !session.dismissedIds.contains(n.id))
        _withLocalDecline(n, session.declines[n.id]),
  ];
  final clock = _clockNotifications(newest, visible, now);
  final clockIds = {for (final n in clock) n.id};
  final answers = [
    for (final n in visible)
      if (!clockIds.contains(n.id) && _staysForAnswer(n, now, session)) n,
  ];
  final answerIds = {for (final n in answers) n.id};
  final news = [
    for (final n in visible)
      if (!clockIds.contains(n.id) && !answerIds.contains(n.id)) n,
  ];

  return NotificationTriage(
    deck: _orderedDeck(
      _cards(
        [
          for (final n in clock) (n, TriageCardKind.clock),
          for (final n in answers) (n, _answerCardKind(n)),
        ],
        now,
        session,
      ),
      session.order,
    ),
    news: _newsEntries(
      [
        for (final n in news)
          if (!session.unreadOnly || n.isUnread) n,
      ],
      now: now,
      session: session,
      tournamentName: tournamentName,
    ),
    unreadOnly: session.unreadOnly,
    unreadCount: countUnreadNotifications(visible),
    readAllTargets: List.unmodifiable([
      for (final n in visible)
        if (n.isUnread && !answerIds.contains(n.id)) n,
    ]),
    isInboxEmpty: visible.isEmpty,
    undo: session.undo,
  );
}

/// Recusada aqui, mas o inbox ainda não sabe: lida e com o desfecho, para os
/// botões não voltarem.
AthleteInboxNotification _withLocalDecline(
  AthleteInboxNotification n,
  TriageDeclineStage? stage,
) {
  if (stage == null || stage == TriageDeclineStage.sending) return n;
  return AthleteInboxNotification(
    id: n.id,
    title: n.title,
    body: n.body,
    type: n.type,
    data: {...n.data, 'inviteResponse': 'declined'},
    read: true,
    dismissed: n.dismissed,
    createdAt: n.createdAt,
  );
}

/// Os lembretes em pé, do mais próximo ao mais distante. A reserva avisada 1 h
/// e 15 min antes é um cartão só, o do aviso mais novo: resolvido ele, o
/// antigo não volta.
List<AthleteInboxNotification> _clockNotifications(
  List<AthleteInboxNotification> newest,
  List<AthleteInboxNotification> visible,
  DateTime now,
) {
  final latestByBooking = <String, String>{};
  for (final n in newest) {
    final bookingId = triageReminderBookingId(n);
    if (bookingId.isNotEmpty) {
      latestByBooking.putIfAbsent(bookingId, () => n.id);
    }
  }
  bool isLatest(AthleteInboxNotification n) =>
      (latestByBooking[triageReminderBookingId(n)] ?? n.id) == n.id;

  return [
    for (final n in visible)
      if (isOnTheClock(n, now) && isLatest(n)) n,
  ]..sort((a, b) => triageExpectedStart(a).compareTo(triageExpectedStart(b)));
}

/// O convite recusado fica no baralho até o desfecho sair, mesmo já lido.
bool _staysForAnswer(
  AthleteInboxNotification n,
  DateTime now,
  NotificationTriageSession session,
) => switch (session.declines[n.id]) {
  TriageDeclineStage.sending || TriageDeclineStage.declined => true,
  TriageDeclineStage.settled => false,
  null => isAwaitingAnswer(n, now),
};

/// Sem ação é o convite que acabou de ser recusado.
TriageCardKind _answerCardKind(AthleteInboxNotification n) =>
    switch (triageAnswerKind(n)) {
      TriageAnswerKind.invite || null => TriageCardKind.invite,
      TriageAnswerKind.payment => TriageCardKind.payment,
      TriageAnswerKind.score => TriageCardKind.score,
      TriageAnswerKind.other => TriageCardKind.generic,
    };

/// [natural] já vem na ordem do baralho.
List<TriageCard> _cards(
  List<(AthleteInboxNotification, TriageCardKind)> natural,
  DateTime now,
  NotificationTriageSession session,
) => [
  for (final (index, (n, kind)) in natural.indexed)
    _card(n, kind, position: index + 1, now: now, session: session),
];

TriageCard _card(
  AthleteInboxNotification n,
  TriageCardKind kind, {
  required int position,
  required DateTime now,
  required NotificationTriageSession session,
}) {
  final startsAt = kind == TriageCardKind.clock ? triageBookingStart(n) : null;
  return TriageCard(
    item: _item(n, now),
    kind: kind,
    position: position,
    startsAt: startsAt,
    minutesUntilStart: startsAt == null ? null : _minutesUntil(startsAt, now),
    decline: session.declines[n.id],
  );
}

int _minutesUntil(DateTime start, DateTime now) =>
    (start.difference(now).inMilliseconds / Duration.millisecondsPerMinute)
        .ceil();

/// Trazidos na frente, adiados no fim, o resto na ordem natural.
List<TriageCard> _orderedDeck(List<TriageCard> natural, TriageDeckOrder order) {
  final byId = {for (final card in natural) card.id: card};
  final front = [for (final id in order.front) ?byId[id]];
  final deferred = [for (final id in order.deferred) ?byId[id]];
  final moved = {...front, ...deferred};
  return List.unmodifiable([
    ...front,
    for (final card in natural)
      if (!moved.contains(card)) card,
    ...deferred,
  ]);
}

List<TriageNewsEntry> _newsEntries(
  List<AthleteInboxNotification> news, {
  required DateTime now,
  required NotificationTriageSession session,
  required String? Function(String)? tournamentName,
}) {
  final byTournament = <String, List<AthleteInboxNotification>>{};
  for (final n in news) {
    final id = _tournamentIdOf(n);
    if (id.isNotEmpty) (byTournament[id] ??= []).add(n);
  }

  final entries = <TriageNewsEntry>[];
  for (final n in news) {
    final id = _tournamentIdOf(n);
    final group = byTournament[id] ?? const [];
    if (group.length < kTriagePileMinimum) {
      entries.add(TriageNewsRow(_item(n, now)));
      continue;
    }
    // A pilha entra no lugar da mais nova; as outras já estão nela.
    if (!identical(group.first, n)) continue;
    final name = tournamentName?.call(id)?.trim() ?? '';
    entries.add(
      TriageNewsPile(
        tournamentId: id,
        title: name.isEmpty ? kTriagePileFallbackTitle : name,
        items: List.unmodifiable([for (final m in group) _item(m, now)]),
        isOpen: session.openPiles.contains(id),
      ),
    );
  }
  return List.unmodifiable(entries);
}

String _tournamentIdOf(AthleteInboxNotification n) =>
    (n.data['tournamentId'] ?? '').trim();

TriageItem _item(AthleteInboxNotification n, DateTime now) => TriageItem(
  notification: n,
  presentation: notificationPresentation(n),
  timeLabel: notificationRelativeTimeLabel(n.createdAt, now),
);
