import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/data/athlete_notifications_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';

/// Sábado 16/01/2027, 18:10 em São Paulo.
final triageNow = DateTime.utc(2027, 1, 16, 21, 10);

/// Uma notificação do inbox; o padrão é não lida, criada há [ago].
AthleteInboxNotification triageNotification(
  String id, {
  String type = 'general',
  Duration ago = const Duration(minutes: 5),
  Map<String, String> data = const {},
  bool read = false,
  bool dismissed = false,
  String title = 'Título',
  String body = 'Corpo',
}) => AthleteInboxNotification(
  id: id,
  title: title,
  body: body,
  type: type,
  data: data,
  read: read,
  dismissed: dismissed,
  createdAt: triageNow.subtract(ago),
);

AthleteInboxNotification bookingReminder(
  String id, {
  String type = 'arena_booking_1h_reminder',
  String date = '2027-01-16',
  String startTime = '19:00',
  String bookingId = '',
  Duration ago = const Duration(minutes: 10),
  bool read = false,
  bool dismissed = false,
}) => triageNotification(
  id,
  type: type,
  ago: ago,
  read: read,
  dismissed: dismissed,
  data: {'date': date, 'startTime': startTime, 'bookingId': bookingId},
);

AthleteInboxNotification partnerInvite(
  String id, {
  String? inviteId,
  String response = '',
  Duration ago = const Duration(minutes: 25),
  bool read = false,
}) => triageNotification(
  id,
  type: 'tournament_partner_invite',
  title: 'Convite de dupla',
  body: 'Rafa Lima te chamou para a Copa Verão de Vôlei de Praia.',
  ago: ago,
  read: read,
  data: {
    'inviteId': inviteId ?? 'invite-$id',
    if (response.isNotEmpty) 'inviteResponse': response,
  },
);

AthleteInboxNotification paymentReminder(
  String id, {
  Duration ago = const Duration(hours: 2),
  bool read = false,
}) => triageNotification(
  id,
  type: 'tournament_payment_reminder',
  title: 'Pagamento pendente',
  ago: ago,
  read: read,
  data: const {'tournamentId': 'open', 'registrationId': 'r1'},
);

AthleteInboxNotification tournamentNews(
  String id, {
  String tournamentId = 'copa',
  Duration ago = const Duration(hours: 1),
  bool read = false,
}) => triageNotification(
  id,
  type: 'tournament_communication',
  title: 'Recado do organizador',
  ago: ago,
  read: read,
  data: {'tournamentId': tournamentId},
);

List<String> deckIds(NotificationTriage triage) => [
  for (final card in triage.deck) card.id,
];

/// `a` para linha, `copa[b,c,d]` para pilha.
List<String> newsIds(NotificationTriage triage) => [
  for (final entry in triage.news)
    switch (entry) {
      TriageNewsRow(:final item) => item.id,
      TriageNewsPile(:final tournamentId, :final items) =>
        '$tournamentId[${items.map((i) => i.id).join(',')}]',
    },
];

/// Relógio e temporizadores de mentira, que andam juntos em [elapse].
class FakeTime {
  FakeTime([DateTime? start]) : now = start ?? triageNow;

  DateTime now;
  final List<_FakeTimer> _timers = [];

  DateTime clock() => now;

  Timer timer(Duration duration, void Function() callback) {
    final timer = _FakeTimer(now.add(duration), callback);
    _timers.add(timer);
    return timer;
  }

  int get pendingTimers => _timers.where((t) => t.isActive).length;

  void elapse(Duration duration) {
    final end = now.add(duration);
    while (true) {
      final due =
          _timers.where((t) => t.isActive && !t.at.isAfter(end)).toList()
            ..sort((a, b) => a.at.compareTo(b.at));
      if (due.isEmpty) break;
      now = due.first.at;
      due.first.fire();
    }
    now = end;
  }
}

class _FakeTimer implements Timer {
  _FakeTimer(this.at, this._callback);

  final DateTime at;
  final void Function() _callback;

  @override
  bool isActive = true;

  @override
  int get tick => isActive ? 0 : 1;

  @override
  void cancel() => isActive = false;

  void fire() {
    isActive = false;
    _callback();
  }
}

/// Inbox em memória: grava e reemite, como a compensação local do Firestore.
class FakeInbox extends Fake implements AthleteNotificationsRepository {
  FakeInbox(List<AthleteInboxNotification> items) : _items = items;

  List<AthleteInboxNotification> _items;
  final _changes = StreamController<void>.broadcast(sync: true);

  /// `read:a`, `readAll:a,b`, `dismiss:a`, `declined:invite-a`.
  final List<String> writes = [];

  /// De quem era a caixa em cada dispensa gravada.
  final List<String> dismissedBy = [];
  Object? failure;

  /// A caixa falha já ao abrir.
  Object? openFailure;

  void emitError(Object error) => _changes.addError(error);

  void emit(List<AthleteInboxNotification> items) {
    _items = items;
    _changes.add(null);
  }

  @override
  Stream<List<AthleteInboxNotification>> watchInbox(String uid) async* {
    if (openFailure case final error?) throw error;
    yield _items;
    yield* _changes.stream.map((_) => _items);
  }

  @override
  Future<void> markRead(String uid, String notificationId) async {
    _write('read:$notificationId');
    _patch({notificationId}, read: true);
  }

  @override
  Future<void> markAllRead(
    String uid,
    List<AthleteInboxNotification> items,
  ) async {
    final ids = {for (final item in items) item.id};
    _write('readAll:${ids.join(',')}');
    _patch(ids, read: true);
  }

  @override
  Future<void> dismiss(String uid, String notificationId) async {
    dismissedBy.add(uid);
    _write('dismiss:$notificationId');
    _patch({notificationId}, read: true, dismissed: true);
  }

  @override
  Future<void> recordPartnerInviteResponse({
    required String uid,
    required String inviteId,
    required String inviteResponse,
  }) async => _write('$inviteResponse:$inviteId');

  void _write(String entry) {
    writes.add(entry);
    if (failure case final error?) throw error;
  }

  void _patch(Set<String> ids, {required bool read, bool dismissed = false}) =>
      emit([
        for (final item in _items)
          if (!ids.contains(item.id))
            item
          else
            AthleteInboxNotification(
              id: item.id,
              title: item.title,
              body: item.body,
              type: item.type,
              data: item.data,
              read: read,
              dismissed: dismissed || item.dismissed,
              createdAt: item.createdAt,
            ),
      ]);
}

class FakeInviteService extends Fake implements TournamentPartnerInviteService {
  final List<String> declined = [];
  Object? failure;

  /// Segura a resposta do servidor até completar.
  Completer<void>? gate;

  @override
  Future<void> cancelInvite(String inviteId, {bool asDecline = false}) async {
    declined.add('$inviteId:$asDecline');
    await gate?.future;
    if (failure case final error?) throw error;
  }
}
