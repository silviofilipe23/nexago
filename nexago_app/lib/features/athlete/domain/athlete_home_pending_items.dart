import '../../../core/formatting/app_currency_format.dart';
import '../../athlete_billing/domain/athlete_billing.dart';
import '../../athlete_training/domain/athlete_training.dart';
import '../../athlete_training/domain/training_center.dart';
import '../../professor_mode/domain/professor_lesson_plans.dart';
import '../../tournaments/domain/tournament_invite_announcer.dart';
import '../../tournaments/domain/tournament_partner_invite.dart';
import '../../tournaments/domain/tournament_review_logic.dart';
import '../../tournaments/domain/tournament_review_models.dart';
import 'booking_invite_links.dart';
import 'booking_invite_model.dart';

/// O que o atleta precisa resolver, na faixa "Pra resolver" da Início.
enum HomePendingKind {
  overdueCharges,
  bookingInvite,
  partnerInviteReceived,
  tournamentReview,
  partnerInviteWaiting,
  partnerInvitePayment,
  trainingCenterInvite,
  trainingFeedback,
}

/// Cor por função: vermelho é atraso, amarelo é pendente, azul é convite,
/// verde é retorno bom, laranja é ação da nexaGO.
enum HomePendingTone { overdue, pending, invite, good, nexago }

/// Um cartão da faixa. [source] é o modelo de origem (cobrança, convite…),
/// que a tela usa para abrir o destino certo.
class HomePendingItem {
  const HomePendingItem({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.source,
    this.actionLabel,
  });

  final HomePendingKind kind;
  final String id;
  final String title;
  final String subtitle;
  final Object source;

  /// Rótulo da pílula de ação ("Pagar", "Ver"); sem ela o cartão só abre.
  final String? actionLabel;

  HomePendingTone get tone => switch (kind) {
        HomePendingKind.overdueCharges => HomePendingTone.overdue,
        HomePendingKind.partnerInviteWaiting ||
        HomePendingKind.partnerInvitePayment =>
          HomePendingTone.pending,
        HomePendingKind.bookingInvite ||
        HomePendingKind.partnerInviteReceived ||
        HomePendingKind.trainingCenterInvite =>
          HomePendingTone.invite,
        HomePendingKind.trainingFeedback => HomePendingTone.good,
        HomePendingKind.tournamentReview => HomePendingTone.nexago,
      };
}

/// Convites enviados por mim que aparecem na Início (mesmo teto de antes).
const int kHomeOngoingInvitesLimit = 3;

/// Monta a faixa na ordem de antes na Início: cobrança vencida, convites para
/// jogar, convites de dupla recebidos, avaliações, convites enviados, convite
/// de CT e feedback novo do professor.
List<HomePendingItem> buildHomePendingItems({
  required List<AthleteCharge> overdueCharges,
  required List<BookingInvite> bookingInvites,
  required List<TournamentPartnerInvite> receivedPartnerInvites,
  required List<TournamentReviewInvite> pendingReviews,
  required List<TournamentPartnerInvite> ongoingPartnerInvites,
  required String currentUid,
  required List<CenterInvite> centerInvites,
  required LessonPlanView? freshFeedback,
  required DateTime now,
}) {
  return [
    if (overdueCharges.isNotEmpty) _overdueItem(overdueCharges),
    for (final invite in bookingInvites) _bookingInviteItem(invite),
    for (final invite in receivedPartnerInvites)
      _receivedPartnerInviteItem(invite, now),
    for (final review in pendingReviews) _reviewItem(review),
    for (final invite in ongoingPartnerInvites.take(kHomeOngoingInvitesLimit))
      _ongoingPartnerInviteItem(invite, currentUid),
    if (centerInvites.isNotEmpty) _centerInviteItem(centerInvites),
    if (freshFeedback != null && freshFeedback.feedback != null)
      _feedbackItem(freshFeedback),
  ];
}

HomePendingItem _overdueItem(List<AthleteCharge> overdue) {
  final first = overdue.first;
  final total = overdue.fold<double>(0, (sum, c) => sum + c.amountReais);
  final single = overdue.length == 1;
  final payee = first.payee.trim();
  return HomePendingItem(
    kind: HomePendingKind.overdueCharges,
    id: 'charges',
    title:
        single ? '1 cobrança vencida' : '${overdue.length} cobranças vencidas',
    subtitle: payee.isEmpty ? formatBRL(total) : '${formatBRL(total)} · $payee',
    actionLabel: single ? 'Pagar' : 'Ver',
    source: overdue,
  );
}

HomePendingItem _bookingInviteItem(BookingInvite invite) {
  final from = invite.invitedByName.trim().isEmpty
      ? 'Um atleta'
      : invite.invitedByName.trim();
  final start = DateTime.tryParse('${invite.date}T${invite.startTime}');
  final when = start == null ? invite.date : bookingInviteWhenLabel(start);
  final arena = invite.arenaName.trim().isEmpty ? 'Arena' : invite.arenaName;
  return HomePendingItem(
    kind: HomePendingKind.bookingInvite,
    id: 'booking-${invite.id}',
    title: '$from te chamou para jogar',
    subtitle: '$arena · $when',
    source: invite,
  );
}

HomePendingItem _receivedPartnerInviteItem(
  TournamentPartnerInvite invite,
  DateTime now,
) {
  final expiry = inviteExpiryHomeLabel(invite.expiresAt, now)?.toLowerCase();
  return HomePendingItem(
    kind: HomePendingKind.partnerInviteReceived,
    id: 'partner-in-${invite.id}',
    title: inviteeHomeCardTitle(invite),
    subtitle: expiry == null ? 'Falta só você' : 'Falta só você · $expiry',
    source: invite,
  );
}

HomePendingItem _reviewItem(TournamentReviewInvite review) {
  return HomePendingItem(
    kind: HomePendingKind.tournamentReview,
    id: 'review-${review.tournamentId}',
    title: tournamentReviewQuestion(review.tournamentName),
    subtitle: '10 s · fecha ${tournamentReviewDayMonth(review.closesAt)} · '
        '+$kTournamentReviewXp XP',
    source: review,
  );
}

HomePendingItem _ongoingPartnerInviteItem(
  TournamentPartnerInvite invite,
  String currentUid,
) {
  final isInviter = invite.inviterUid == currentUid;
  final partnerName = isInviter ? invite.inviteeName : invite.inviterName;
  final partnerFirst = partnerName.trim().split(' ').first;
  if (invite.isPending) {
    return HomePendingItem(
      kind: HomePendingKind.partnerInviteWaiting,
      id: 'partner-out-${invite.id}',
      title: 'Aguardando $partnerFirst',
      subtitle: 'Convite enviado · toque para ver',
      source: invite,
    );
  }
  return HomePendingItem(
    kind: HomePendingKind.partnerInvitePayment,
    id: 'partner-out-${invite.id}',
    title: '$partnerFirst confirmou',
    subtitle: 'Finalize o pagamento',
    actionLabel: 'Pagar',
    source: invite,
  );
}

HomePendingItem _centerInviteItem(List<CenterInvite> invites) {
  return HomePendingItem(
    kind: HomePendingKind.trainingCenterInvite,
    id: 'center-invites',
    title: invites.length == 1
        ? 'Convite do ${invites.first.centerName}'
        : '${invites.length} convites de centros de treinamento',
    subtitle: 'Ver a turma e aceitar',
    source: invites,
  );
}

HomePendingItem _feedbackItem(LessonPlanView view) {
  return HomePendingItem(
    kind: HomePendingKind.trainingFeedback,
    id: 'feedback-${view.id}',
    title: 'Feedback novo do ${trainingFirstName(view.professorName)}',
    subtitle: '“${view.feedback?.text ?? ''}”',
    source: view,
  );
}
