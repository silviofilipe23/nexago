import '../../../../core/time/nexago_event_timezone.dart';
import '../athlete_inbox_notification.dart';
import '../athlete_notifications_logic.dart';

/// Regras puras da triagem: o que pede resposta e o que corre no relógio. O
/// resto é novidade.

/// O que o atleta resolve ao responder; decide o corpo do cartão.
enum TriageAnswerKind { invite, payment, score, other }

/// Depois disso o pedido sai do baralho e fica só em Novidades.
const Duration kTriageAnswerMaxAge = Duration(days: 7);

/// Consulta com nome de "Ver", mas que abre um convite a responder.
const _inviteLabel = 'ver convite';

/// Oportunidades: dá para ignorar sem deixar ninguém esperando.
const _optionalLabels = {'entrar', 'postar no story'};

/// Critério entre resolver e consultar, pelo rótulo do botão: "Ver …" só
/// mostra e [_optionalLabels] são oferta; todo o resto resolve algo. Botão
/// novo com outro verbo entra no baralho sem mexer aqui.
bool isAnswerActionLabel(String label) {
  final text = label.trim().toLowerCase();
  return text.isNotEmpty &&
      !isViewOnlyActionLabel(label) &&
      !_optionalLabels.contains(text);
}

/// "Ver torneio", "Ver detalhes": só mostra. Em Novidades não vira botão,
/// porque tocar a linha já faz o mesmo.
bool isViewOnlyActionLabel(String label) {
  final text = label.trim().toLowerCase();
  return text != _inviteLabel && (text == 'ver' || text.startsWith('ver '));
}

/// O que a notificação pede, pelas ações de [notificationPresentation]; `null`
/// quando não pede nada (ou quando o botão não leva a lugar nenhum).
TriageAnswerKind? triageAnswerKind(AthleteInboxNotification notification) {
  final presentation = notificationPresentation(notification);
  if (!hasTriageDestination(presentation)) return null;
  for (final action in presentation.actions) {
    if (isAnswerActionLabel(action.label)) return _kindOf(action.label);
  }
  return null;
}

TriageAnswerKind _kindOf(String label) {
  final text = label.trim().toLowerCase();
  if (text == 'aceitar' || text == _inviteLabel) return TriageAnswerKind.invite;
  if (text.startsWith('pagar') || text.contains('pagamento')) {
    return TriageAnswerKind.payment;
  }
  if (text.contains('placar') || text == 'conferir e enviar') {
    return TriageAnswerKind.score;
  }
  return TriageAnswerKind.other;
}

bool hasTriageDestination(AthleteNotificationPresentation presentation) =>
    presentation.externalUrl != null ||
    (presentation.routePath?.isNotEmpty ?? false);

/// Convite de dupla em aberto: o único que se recusa sem sair da tela.
bool canDeclineInPlace(AthleteInboxNotification notification) =>
    notification.type.toLowerCase() == 'tournament_partner_invite' &&
    (notification.data['inviteId'] ?? '').isNotEmpty &&
    notificationPresentation(notification).statusLine == null;

/// Espera resposta: não lida, recente e com ação de resolver.
bool isAwaitingAnswer(AthleteInboxNotification notification, DateTime now) =>
    notification.isUnread &&
    now.difference(notification.createdAt) <= kTriageAnswerMaxAge &&
    triageAnswerKind(notification) != null;

/// [lead]: com quanta antecedência o servidor avisa. [validFor]: por quanto
/// tempo o aviso vale quando o dado não traz o horário.
typedef _Reminder = ({Duration lead, Duration validFor, bool isBooking});

const Map<String, _Reminder> _reminders = {
  'arena_booking_1h_reminder': (
    lead: Duration(hours: 1),
    validFor: Duration(hours: 1),
    isBooking: true,
  ),
  'arena_booking_15m_reminder': (
    lead: Duration(minutes: 15),
    validFor: Duration(minutes: 15),
    isBooking: true,
  ),
  'match_reminder': (
    lead: Duration(hours: 1),
    validFor: Duration(hours: 2),
    isBooking: false,
  ),
};

_Reminder? _reminderOf(AthleteInboxNotification notification) =>
    _reminders[notification.type.toLowerCase()];

/// Lembrete ainda útil: não lido e antes da hora marcada.
bool isOnTheClock(AthleteInboxNotification notification, DateTime now) {
  final reminder = _reminderOf(notification);
  if (reminder == null || !notification.isUnread) return false;
  final start = triageBookingStart(notification);
  if (start != null) return start.isAfter(now);
  return now.difference(notification.createdAt) < reminder.validFor;
}

/// Só para ordenar o relógio, nunca para mostrar: o horário do dado ou, sem
/// ele, a hora do aviso mais a antecedência.
DateTime triageExpectedStart(AthleteInboxNotification notification) =>
    triageBookingStart(notification) ??
    notification.createdAt.add(
      _reminderOf(notification)?.lead ?? Duration.zero,
    );

/// A reserva do lembrete; vazio quando não é lembrete de reserva.
String triageReminderBookingId(AthleteInboxNotification notification) =>
    _reminderOf(notification)?.isBooking ?? false
    ? (notification.data['bookingId'] ?? '').trim()
    : '';

final _dateFormat = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final _timeFormat = RegExp(r'^(\d{2}):(\d{2})');

/// Início da reserva: `date` (`AAAA-MM-DD`) e `startTime` (`HH:mm…`) na parede
/// de São Paulo, como em `functions/src/arena-booking-reminders.ts`. `null`
/// quando não é lembrete de reserva ou o formato não serve.
DateTime? triageBookingStart(AthleteInboxNotification notification) {
  if (!(_reminderOf(notification)?.isBooking ?? false)) return null;
  final date = _dateFormat.firstMatch((notification.data['date'] ?? '').trim());
  final time = _timeFormat.firstMatch(
    (notification.data['startTime'] ?? '').trim(),
  );
  if (date == null || time == null) return null;

  final [year, month, day] = [for (var i = 1; i <= 3; i++) _int(date, i)];
  final [hour, minute] = [for (var i = 1; i <= 2; i++) _int(time, i)];
  final calendar = DateTime.utc(year, month, day);
  // O DateTime aceita 31/02 e vira março: conferir a volta.
  final dateExists = calendar.month == month && calendar.day == day;
  if (!dateExists || hour > 23 || minute > 59) return null;
  return nexagoEventDateTime(
    year: year,
    month: month,
    day: day,
    hour: hour,
    minute: minute,
  );
}

int _int(RegExpMatch match, int group) => int.parse(match.group(group)!);
