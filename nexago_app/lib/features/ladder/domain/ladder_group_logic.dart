import 'ladder_calendar.dart';
import 'ladder_group.dart';

/// Prazo para os outros do grupo contestarem o placar lançado
/// (`CONTEST_WINDOW_MS` do servidor).
const Duration ladderContestWindow = Duration(hours: 24);

/// O que o atleta tem a fazer (ou esperar) no grupo agora. Uma tela só, que
/// muda o cartão de cima conforme a rodada anda.
enum LadderGroupStep {
  /// Grupo fechado: vale a classificação gravada.
  closed,

  /// Alguém levou W.O.: o grupo não joga nesta rodada (Fase 1, sem coringa).
  walkover,

  /// Sou quem marca e ninguém propôs data.
  proposeDate,

  /// Ninguém propôs ainda; quem marca é outro.
  waitProposal,

  /// Há proposta que eu ainda não respondi.
  answer,

  /// Sou o 1º do grupo, sem consenso, nos dias 6 e 7: fixo uma das datas.
  fixDate,

  /// Propostas respondidas, data ainda não fechada.
  waitSchedule,

  /// Data marcada, jogo ainda não aconteceu.
  waitGame,

  /// O jogo já passou e ninguém lançou o placar.
  reportResult,

  /// Outro lançou o placar e ainda dá para contestar (24h).
  checkResult,

  /// Placar lançado, em conferência pelos outros.
  resultReported,

  /// Placar contestado: o organizador decide.
  contested,

  /// Placar confirmado: falta só o fechamento da rodada.
  confirmed,
}

/// O mais bem ranqueado ainda no grupo: quem fixa a data sem consenso.
String? firstOfGroup(LadderGroup group) {
  for (final uid in group.athleteIds) {
    if (!group.walkovers.containsKey(uid)) return uid;
  }
  return null;
}

LadderProposal? fixedProposalOf(LadderGroup group) {
  final fixed = group.fixed;
  return fixed == null ? null : group.proposalById(fixed.proposalId);
}

/// Propostas que o atleta ainda não respondeu (as dele não contam).
List<LadderProposal> unansweredBy(LadderGroup group, String uid) => [
      for (final p in group.proposals)
        if (p.answerOf(uid) == null) p,
    ];

bool canContest(LadderGroup group, String uid, DateTime now) {
  if (group.isClosed || group.resultStatus != LadderResultStatus.reported) {
    return false;
  }
  if (!group.includes(uid) || group.reportedBy == uid) return false;
  final reportedAt = group.reportedAt;
  if (reportedAt == null) return false;
  return now.isBefore(reportedAt.add(ladderContestWindow));
}

/// Quando o prazo de contestar acaba; `null` sem placar lançado.
DateTime? contestDeadline(LadderGroup group) =>
    group.reportedAt?.add(ladderContestWindow);

/// Agendamento ainda aberto: sem W.O., sem placar e com o grupo aberto (as
/// mesmas travas de `assertSchedulingOpen` no servidor).
bool isSchedulingOpen(LadderGroup group) =>
    !group.isClosed &&
    !group.hasWalkover &&
    group.resultStatus == LadderResultStatus.none;

bool canFixDate(
  LadderGroup group,
  String uid,
  LadderRoundWindow? window,
  DateTime now,
) =>
    isSchedulingOpen(group) &&
    group.fixed == null &&
    group.proposals.isNotEmpty &&
    firstOfGroup(group) == uid &&
    window != null &&
    window.canFixAt(now);

/// Lançar o placar: data fixada e o horário dela já passou.
bool canReportResult(LadderGroup group, String uid, DateTime now) {
  if (!isSchedulingOpen(group) || !group.includes(uid)) return false;
  final startsAt = fixedProposalOf(group)?.startsAt;
  return startsAt != null && !now.isBefore(startsAt);
}

/// Propor data: até o fim da rodada, enquanto o agendamento está aberto.
bool canProposeDate(
  LadderGroup group,
  String uid,
  LadderRoundWindow? window,
  DateTime now,
) =>
    isSchedulingOpen(group) &&
    group.includes(uid) &&
    (window == null || now.isBefore(window.endsAt));

/// `null` quando o atleta não é do grupo (quem só olha não tem passo).
LadderGroupStep? groupStepFor(
  LadderGroup group,
  String uid,
  LadderRoundWindow? window,
  DateTime now,
) {
  if (!group.includes(uid)) return null;
  if (group.isClosed) return LadderGroupStep.closed;
  if (group.hasWalkover) return LadderGroupStep.walkover;
  switch (group.resultStatus) {
    case LadderResultStatus.confirmed:
      return LadderGroupStep.confirmed;
    case LadderResultStatus.contested:
      return LadderGroupStep.contested;
    case LadderResultStatus.reported:
      return canContest(group, uid, now)
          ? LadderGroupStep.checkResult
          : LadderGroupStep.resultReported;
    case LadderResultStatus.none:
      break;
  }
  final fixed = fixedProposalOf(group);
  if (fixed != null) {
    final startsAt = fixed.startsAt;
    return startsAt != null && now.isBefore(startsAt)
        ? LadderGroupStep.waitGame
        : LadderGroupStep.reportResult;
  }
  if (group.proposals.isEmpty) {
    return group.responsibleId == uid
        ? LadderGroupStep.proposeDate
        : LadderGroupStep.waitProposal;
  }
  if (canFixDate(group, uid, window, now)) return LadderGroupStep.fixDate;
  if (unansweredBy(group, uid).isNotEmpty) return LadderGroupStep.answer;
  return LadderGroupStep.waitSchedule;
}

/// O lado do atleta em cada jogo (para o placar do ponto de vista dele).
String? sideOf(LadderGame game, String uid) {
  if (game.sideA.contains(uid)) return 'A';
  if (game.sideB.contains(uid)) return 'B';
  return null;
}

/// Quantos aceitaram a proposta (o autor conta).
int yesCount(LadderGroup group, LadderProposal proposal) => group.athleteIds
    .where((uid) => proposal.answerOf(uid) == LadderAnswer.yes)
    .length;
