import 'package:intl/intl.dart';

import '../../athlete/domain/athlete_firestore_codes.dart';
import 'friendly_match_models.dart';

/// Bora Jogar — lógica pura de apresentação/ação (testável sem Firestore).

enum FriendlyMatchCheckInWindow { notOpen, open, closed }

enum FriendlyMatchNextAction {
  /// É a vez deste atleta responder (aceitar/recusar/contrapor).
  respond,

  /// Aguardando a resposta de outra pessoa (convidado ou organizador).
  waitingResponse,

  /// Organizador com vaga aberta (recusada/expirada) para repor.
  fillOpenSlot,

  /// O convite deste atleta venceu (a UI mostra antes do sweeper rodar).
  expired,

  /// Jogo confirmado, mas a janela de check-in ainda não abriu.
  waitingCheckInWindow,

  /// Janela aberta e este atleta ainda não fez check-in.
  checkInAvailable,

  /// Este atleta já fez check-in; falta alguém.
  checkInWaitingOther,

  /// Jogo realizado e há alguém que este atleta ainda não avaliou.
  review,

  /// Já avaliou todo mundo; aguardando o reveal (avaliação dos outros ou prazo).
  reviewWaitingOther,

  /// Nada a fazer (estados terminais ou janela encerrada).
  finished,
}

/// Convite pendente vencido do ponto de vista de [uid]: a própria vaga, para
/// o convidado; a única vaga, para o organizador de um convite 1:1. A UI usa
/// isto para mostrar "Expirado" já; o sweeper (a cada 5 min) persiste depois.
bool isClientExpired(FriendlyMatch match, String uid, DateTime now) {
  if (!match.status.isPendingResponse) return false;
  final own = match.isOrganizer(uid) ? null : match.slotOf(uid);
  if (own != null) {
    return own.status == FriendlySlotStatus.expired || own.isClientExpired(now);
  }
  if (!match.isOrganizer(uid) || !match.isOneOnOne || match.slots.isEmpty) {
    return false;
  }
  final only = match.slots.first;
  return only.status == FriendlySlotStatus.expired || only.isClientExpired(now);
}

FriendlyMatchCheckInWindow checkInWindowState(
    FriendlyMatch match, DateTime now) {
  final openAt = match.checkInOpenAt;
  final closeAt = match.checkInCloseAt;
  if (openAt == null || closeAt == null) {
    return FriendlyMatchCheckInWindow.notOpen;
  }
  if (now.isBefore(openAt)) return FriendlyMatchCheckInWindow.notOpen;
  if (now.isAfter(closeAt)) return FriendlyMatchCheckInWindow.closed;
  return FriendlyMatchCheckInWindow.open;
}

/// Espelho de isCancellationPenalized do backend: cancelar faltando menos
/// que a janela de antecedência (ou depois do horário) penaliza a reputação.
bool cancellationIsPenalized(
  FriendlyMatch match,
  FriendlyMatchConfig config,
  DateTime now,
) {
  final window = Duration(hours: config.cancellationPenaltyWindowHours);
  return match.scheduledAt.difference(now) < window;
}

/// Quem [uid] ainda precisa avaliar. O app não lê as notas privadas, então
/// [submittedReviewees] (avaliações enviadas nesta sessão) completa o que o
/// doc só mostra depois do reveal do par.
List<String> pendingReviewTargets(
  FriendlyMatch match,
  String uid, {
  Set<String> submittedReviewees = const {},
}) {
  if (match.status != FriendlyMatchStatus.completed) return const [];
  return match
      .unrevealedReviewTargetsFor(uid)
      .where((other) => !submittedReviewees.contains(other))
      .toList();
}

FriendlyMatchNextAction nextActionFor(
  String uid,
  FriendlyMatch match,
  DateTime now, {
  Set<String> submittedReviewees = const {},
}) {
  switch (match.status) {
    case FriendlyMatchStatus.filling:
      return _fillingActionFor(uid, match, now);
    case FriendlyMatchStatus.confirmed:
      switch (checkInWindowState(match, now)) {
        case FriendlyMatchCheckInWindow.notOpen:
          return FriendlyMatchNextAction.waitingCheckInWindow;
        case FriendlyMatchCheckInWindow.open:
          return match.hasCheckedIn(uid)
              ? FriendlyMatchNextAction.checkInWaitingOther
              : FriendlyMatchNextAction.checkInAvailable;
        case FriendlyMatchCheckInWindow.closed:
          return FriendlyMatchNextAction.finished;
      }
    case FriendlyMatchStatus.completed:
      return pendingReviewTargets(
        match,
        uid,
        submittedReviewees: submittedReviewees,
      ).isEmpty
          ? FriendlyMatchNextAction.reviewWaitingOther
          : FriendlyMatchNextAction.review;
    case FriendlyMatchStatus.cancelled:
    case FriendlyMatchStatus.noShow:
    case FriendlyMatchStatus.unfilled:
    case FriendlyMatchStatus.reviewed:
      return FriendlyMatchNextAction.finished;
  }
}

FriendlyMatchNextAction _fillingActionFor(
  String uid,
  FriendlyMatch match,
  DateTime now,
) {
  if (isClientExpired(match, uid, now)) {
    return match.isOrganizer(uid)
        ? FriendlyMatchNextAction.fillOpenSlot
        : FriendlyMatchNextAction.expired;
  }
  if (match.respondingSlotFor(uid) != null) {
    return FriendlyMatchNextAction.respond;
  }
  if (match.isOrganizer(uid) && match.openSlotsAt(now).isNotEmpty) {
    return FriendlyMatchNextAction.fillOpenSlot;
  }
  final own = match.slotOf(uid);
  if (own != null && own.status.isOpen) {
    return FriendlyMatchNextAction.finished;
  }
  return FriendlyMatchNextAction.waitingResponse;
}

/// Feedback de "Aceitar": a última vaga fecha o jogo; antes disso, só a
/// presença de quem aceitou fica confirmada.
String friendlyMatchAcceptSuccessMessage(FriendlyMatch match) {
  final missingAfter = match.missingCount - 1;
  if (missingAfter <= 0) return 'Deu match! Jogo confirmado 🎉';
  return missingAfter == 1
      ? 'Presença confirmada! Falta 1 vaga para fechar o jogo.'
      : 'Presença confirmada! Faltam $missingAfter vagas para fechar o jogo.';
}

/// Esportes jogados em dupla contra dupla: o jogo fecha com 3 convidados.
const _doublesSports = {'VOLEI_PRAIA', 'BEACH_TENNIS', 'FUTEVOLEI', 'PADEL'};

/// Quantos convidados sugerir no construtor (o organizador pode mudar).
/// "Formar dupla" é sempre 1:1.
int suggestedInviteeCount(String sport, FriendlyMatchObjective objective) {
  if (objective == FriendlyMatchObjective.partner) return 1;
  return _doublesSports.contains(sport.trim().toUpperCase()) ? 3 : 1;
}

/// "Falta 1 vaga" / "Faltam 3 vagas".
String friendlyMatchMissingSlotsLabel(FriendlyMatch match) {
  final missing = match.missingCount;
  return missing == 1 ? 'Falta 1 vaga' : 'Faltam $missing vagas';
}

String? compatibilityLabel(int? scoreAtSend) {
  if (scoreAtSend == null) return null;
  return '$scoreAtSend% compatível';
}

String friendlyMatchSportLabel(String sportCode) {
  final trimmed = sportCode.trim();
  if (trimmed.isEmpty) return '';
  return AthleteFirestoreCodes.sportFirestoreToLabel(trimmed) ?? trimmed;
}

/// Linha principal do card: objetivo · esporte · data/hora.
String friendlyMatchSummaryLine(FriendlyMatch match) {
  final when = DateFormat("EEE, d 'de' MMM · HH:mm", 'pt_BR')
      .format(match.scheduledAt.toLocal());
  final sport = friendlyMatchSportLabel(match.sport);
  final parts = <String>[match.objective.label];
  if (sport.isNotEmpty) parts.add(sport);
  parts.add(when);
  return parts.join(' · ');
}

/// Subtítulo do card de perfil no detalhe: objetivo · esporte.
String friendlyMatchProfileSubtitle(FriendlyMatch match) {
  final sport = friendlyMatchSportLabel(match.sport);
  if (sport.isEmpty) return match.objective.label;
  return '${match.objective.label} · $sport';
}

/// Data/hora do jogo no detalhe — "sábado, 11 de julho · 17:00".
String friendlyMatchDetailWhenLabel(DateTime at) {
  final formatted =
      DateFormat("EEEE, d 'de' MMMM · HH:mm", 'pt_BR').format(at.toLocal());
  return formatted.replaceAll('.', '');
}

/// Rótulo de evento no passado — "hoje às 09:12", "ontem às 18:30".
String friendlyMatchEventTimeLabel(DateTime at, DateTime now) {
  final local = at.toLocal();
  final reference = now.toLocal();
  final today = DateTime(reference.year, reference.month, reference.day);
  final eventDay = DateTime(local.year, local.month, local.day);
  final time = DateFormat('HH:mm').format(local);
  if (eventDay == today) return 'hoje às $time';
  if (eventDay == today.subtract(const Duration(days: 1))) {
    return 'ontem às $time';
  }
  final date = DateFormat("d 'de' MMM · HH:mm", 'pt_BR')
      .format(local)
      .replaceAll('.', '');
  return date;
}

/// Tempo relativo curto — "há 4 min", "há 2 h".
String friendlyMatchRelativeTimeLabel(DateTime at, DateTime now) {
  final diff = now.difference(at);
  if (diff.inMinutes < 1) return 'agora';
  if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'há ${diff.inHours} h';
  if (diff.inDays == 1) return 'ontem';
  if (diff.inDays < 7) return 'há ${diff.inDays} dias';
  return friendlyMatchEventTimeLabel(at, now);
}

enum FriendlyMatchTimelineStepState { done, current }

class FriendlyMatchTimelineStep {
  const FriendlyMatchTimelineStep({
    required this.title,
    this.subtitle,
    required this.state,
  });

  final String title;
  final String? subtitle;
  final FriendlyMatchTimelineStepState state;
}

/// Passos da linha do tempo no detalhe do convite.
List<FriendlyMatchTimelineStep> friendlyMatchTimelineSteps({
  required FriendlyMatch match,
  required String uid,
  required FriendlyMatchNextAction action,
  required DateTime now,
}) {
  final others = match.othersLabel(uid);
  final created = match.createdAt ?? match.scheduledAt;
  final createdLabel = friendlyMatchEventTimeLabel(created, now);

  switch (action) {
    case FriendlyMatchNextAction.waitingResponse:
      if (match.isCountered) {
        return [
          FriendlyMatchTimelineStep(
            title: 'Contraproposta enviada',
            subtitle: createdLabel,
            state: FriendlyMatchTimelineStepState.done,
          ),
          const FriendlyMatchTimelineStep(
            title: 'Aguardando resposta',
            state: FriendlyMatchTimelineStepState.current,
          ),
        ];
      }
      final ownSlot = match.slotOf(uid);
      return [
        FriendlyMatchTimelineStep(
          title: ownSlot != null ? 'Convite recebido' : 'Convite enviado',
          subtitle: createdLabel,
          state: FriendlyMatchTimelineStepState.done,
        ),
        if (ownSlot?.status == FriendlySlotStatus.accepted)
          FriendlyMatchTimelineStep(
            title: 'Você confirmou presença',
            subtitle: ownSlot?.respondedAt != null
                ? friendlyMatchRelativeTimeLabel(ownSlot!.respondedAt!, now)
                : null,
            state: FriendlyMatchTimelineStepState.done,
          ),
        FriendlyMatchTimelineStep(
          title: match.isOneOnOne
              ? 'Aguardando resposta'
              : 'Aguardando resposta · ${friendlyMatchMissingSlotsLabel(match)}',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.fillOpenSlot:
      return [
        FriendlyMatchTimelineStep(
          title: 'Convite enviado',
          subtitle: createdLabel,
          state: FriendlyMatchTimelineStepState.done,
        ),
        FriendlyMatchTimelineStep(
          title: match.openSlotsAt(now).length == 1
              ? 'Uma vaga ficou aberta — convide outra pessoa'
              : 'Vagas abertas — convide outras pessoas',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.respond:
      return [
        FriendlyMatchTimelineStep(
          title: match.isCountered
              ? 'Contraproposta recebida'
              : 'Convite recebido',
          subtitle: createdLabel,
          state: FriendlyMatchTimelineStepState.done,
        ),
        const FriendlyMatchTimelineStep(
          title: 'Aguardando sua resposta',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.expired:
      return [
        FriendlyMatchTimelineStep(
          title: 'Convite recebido',
          subtitle: createdLabel,
          state: FriendlyMatchTimelineStepState.done,
        ),
        const FriendlyMatchTimelineStep(
          title: 'Convite expirado',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.waitingCheckInWindow:
      return [
        const FriendlyMatchTimelineStep(
          title: 'Jogo confirmado',
          state: FriendlyMatchTimelineStepState.done,
        ),
        const FriendlyMatchTimelineStep(
          title: 'Check-in abre 30 min antes',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.checkInAvailable:
      return [
        const FriendlyMatchTimelineStep(
          title: 'Jogo confirmado',
          state: FriendlyMatchTimelineStepState.done,
        ),
        const FriendlyMatchTimelineStep(
          title: 'Faça check-in na arena',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.checkInWaitingOther:
      final missing = [
        for (final p in match.otherUids(uid))
          if (!match.hasCheckedIn(p)) p,
      ];
      return [
        FriendlyMatchTimelineStep(
          title: 'Check-in feito',
          subtitle: friendlyMatchRelativeTimeLabel(
            match.checkIns[uid] ?? now,
            now,
          ),
          state: FriendlyMatchTimelineStepState.done,
        ),
        FriendlyMatchTimelineStep(
          title: missing.length == 1
              ? 'Aguardando check-in de ${match.nameOf(missing.first)}'
              : 'Aguardando check-in de ${missing.length} pessoas',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.review:
      return [
        const FriendlyMatchTimelineStep(
          title: 'Jogo realizado',
          state: FriendlyMatchTimelineStepState.done,
        ),
        const FriendlyMatchTimelineStep(
          title: 'Avalie o jogo',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.reviewWaitingOther:
      return [
        const FriendlyMatchTimelineStep(
          title: 'Avaliação enviada',
          state: FriendlyMatchTimelineStepState.done,
        ),
        FriendlyMatchTimelineStep(
          title: 'Aguardando avaliação de $others',
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];

    case FriendlyMatchNextAction.finished:
      final ownSlot = match.slotOf(uid);
      final title = switch (match.status) {
        FriendlyMatchStatus.filling
            when ownSlot?.status == FriendlySlotStatus.declined =>
          'Convite recusado',
        FriendlyMatchStatus.filling => 'Convite encerrado',
        FriendlyMatchStatus.cancelled => 'Jogo cancelado',
        FriendlyMatchStatus.noShow => 'Jogo não realizado',
        FriendlyMatchStatus.unfilled => 'As vagas não fecharam a tempo',
        FriendlyMatchStatus.reviewed => 'Jogo concluído',
        _ => 'Encerrado',
      };
      return [
        FriendlyMatchTimelineStep(
          title: title,
          state: FriendlyMatchTimelineStepState.current,
        ),
      ];
  }
}
