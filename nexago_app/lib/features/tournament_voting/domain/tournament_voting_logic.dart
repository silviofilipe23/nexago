import 'package:cloud_functions/cloud_functions.dart';

import 'tournament_voting.dart';

/// Qual tela da votação mostrar (mesma regra do portal, sem o estado de
/// login: o app sempre tem sessão).
enum VotingScreenState {
  unavailable,
  choose,
  voted,

  /// Voto guardado, mas ainda sem celular confirmado (RD1).
  pendingPhone,
  finalStretch,
  closedWaiting,
  result,
}

/// Voto em candidato que ainda está na categoria; senão a tela ignora o voto.
bool _ballotOnValidCandidate(VotingStandings s, VotingBallot? ballot) =>
    ballot != null && s.candidates.any((c) => c.uid == ballot.candidateUid);

VotingScreenState votingScreenState({
  required VotingStandings? standings,
  required VotingBallot? myBallot,
}) {
  if (standings == null) return VotingScreenState.unavailable;
  switch (standings.phase) {
    case VotingPhase.waiting:
    case VotingPhase.cancelled:
      return VotingScreenState.unavailable;
    case VotingPhase.announced:
      return VotingScreenState.result;
    case VotingPhase.closed:
      return VotingScreenState.closedWaiting;
    case VotingPhase.open:
    case VotingPhase.finalStretch:
      final valid = _ballotOnValidCandidate(standings, myBallot);
      if (valid && myBallot!.pendingPhone) {
        return VotingScreenState.pendingPhone;
      }
      if (standings.phase == VotingPhase.finalStretch) {
        return VotingScreenState.finalStretch;
      }
      return valid ? VotingScreenState.voted : VotingScreenState.choose;
  }
}

enum CandidateRowState { enabled, self, teammate }

/// Colega = candidato com o mesmo `teamId` do candidato [viewerUid].
CandidateRowState candidateRowState({
  required String viewerUid,
  required VotingCandidate candidate,
  required List<VotingCandidate> all,
}) {
  if (viewerUid.isNotEmpty && candidate.uid == viewerUid) {
    return CandidateRowState.self;
  }
  final me = all.where((c) => c.uid == viewerUid).firstOrNull;
  if (me != null && me.teamId.isNotEmpty && me.teamId == candidate.teamId) {
    return CandidateRowState.teammate;
  }
  return CandidateRowState.enabled;
}

const votingGenericErrorText = 'Não foi possível registrar o voto.';

const _reasonTexts = <String, String>{
  'voting_closed': 'A votação já fechou.',
  'self_vote': 'Não dá para votar em si mesmo.',
  'teammate_vote': 'Não dá para votar no parceiro.',
  'phone_taken': 'Este celular já votou nesta categoria.',
  'not_candidate': 'Esse atleta não está mais na categoria.',
  'voting_disabled': 'Esta votação não está disponível.',
};

/// Frase pronta para o `details.reason` das callables de voto.
String votingErrorText(String? reason) =>
    _reasonTexts[reason] ?? votingGenericErrorText;

/// `details.reason` de um erro de callable; `null` se não houver.
/// `friendlyErrorMessage` não lê `details`: a tela combina os dois, usando
/// [votingErrorText] quando [votingErrorReason] devolver algo.
String? votingErrorReason(Object error) {
  if (error is! FirebaseFunctionsException) return null;
  final details = error.details;
  if (details is Map && details['reason'] is String) {
    return details['reason'] as String;
  }
  return null;
}
