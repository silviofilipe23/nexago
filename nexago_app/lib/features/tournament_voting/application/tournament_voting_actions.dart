import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../athlete/phone_verification/presentation/phone_verification_sheet.dart';
import '../domain/tournament_voting.dart';
import '../domain/tournament_voting_logic.dart';
import '../domain/tournament_voting_repository.dart';
import 'tournament_voting_providers.dart';

/// Abre a confirmação do celular; devolve o telefone confirmado ou `null`
/// (fechou sem confirmar).
typedef VotingPhoneVerifier = Future<String?> Function(BuildContext context);

final votingPhoneVerifierProvider = Provider<VotingPhoneVerifier>(
  (ref) => (context) => showPhoneVerificationSheet(context: context),
);

const votingPhoneRetryText =
    'Seu celular ainda não foi confirmado. Tente de novo.';

/// Resultado de uma tentativa de voto.
sealed class VoteOutcome {
  const VoteOutcome();
}

/// O voto conta.
final class VoteCounted extends VoteOutcome {
  const VoteCounted(this.weight);

  final int weight;
}

/// O voto está guardado, mas só conta com o celular confirmado (A5).
/// [notice] = aviso para a tela (celular ainda não confirmado, erro na
/// segunda chamada); `null` quando o sheet foi fechado sem confirmar.
final class VotePendingPhone extends VoteOutcome {
  const VotePendingPhone({this.notice});

  final String? notice;
}

/// O voto não foi registrado.
final class VoteFailed extends VoteOutcome {
  const VoteFailed(this.message);

  final String message;
}

/// Frase do erro de voto: o texto do `details.reason`, senão a frase
/// amigável. Nunca o erro cru.
String votingErrorMessage(Object error) {
  final reason = votingErrorReason(error);
  if (reason != null) return votingErrorText(reason);
  return friendlyErrorMessage(
    error,
    action: 'Não foi possível registrar o voto',
    logReason: 'tournament_voting_cast',
  );
}

/// Vota; se o servidor pedir o celular (`pending_phone`), abre a confirmação
/// e, com o celular confirmado, vota de novo no mesmo candidato UMA vez.
Future<VoteOutcome> castVoteWithPhone({
  required TournamentVotingService service,
  required VotingKey key,
  required String candidateUid,
  required Future<String?> Function() confirmPhone,
}) async {
  final CastVoteResult first;
  try {
    first = await _cast(service, key, candidateUid);
  } catch (e) {
    return VoteFailed(votingErrorMessage(e));
  }
  if (first.status == CastVoteStatus.counted) return VoteCounted(first.weight);
  return _confirmThenRevote(
    service: service,
    key: key,
    candidateUid: candidateUid,
    confirmPhone: confirmPhone,
  );
}

/// Voto já guardado (A5): vota de novo no mesmo candidato primeiro — o
/// celular pode ter sido confirmado em outro lugar (portal, tentativa
/// anterior) e aí conta sem outro SMS. Só se o servidor ainda pedir o celular
/// abre a confirmação e vota de novo UMA vez. Nunca repete sozinho.
Future<VoteOutcome> confirmPhoneAndRevote({
  required TournamentVotingService service,
  required VotingKey key,
  required String candidateUid,
  required Future<String?> Function() confirmPhone,
}) async {
  try {
    final direct = await _cast(service, key, candidateUid);
    if (direct.status == CastVoteStatus.counted) {
      return VoteCounted(direct.weight);
    }
  } catch (e) {
    return VotePendingPhone(notice: votingErrorMessage(e));
  }
  return _confirmThenRevote(
    service: service,
    key: key,
    candidateUid: candidateUid,
    confirmPhone: confirmPhone,
  );
}

/// Confirma o celular e vota de novo no mesmo candidato — o servidor só
/// promove o voto pendente com um voto novo. Sem celular, não chama o servidor.
Future<VoteOutcome> _confirmThenRevote({
  required TournamentVotingService service,
  required VotingKey key,
  required String candidateUid,
  required Future<String?> Function() confirmPhone,
}) async {
  final phone = await confirmPhone();
  if (phone == null) return const VotePendingPhone();
  try {
    final result = await _cast(service, key, candidateUid);
    return result.status == CastVoteStatus.counted
        ? VoteCounted(result.weight)
        : const VotePendingPhone(notice: votingPhoneRetryText);
  } catch (e) {
    return VotePendingPhone(notice: votingErrorMessage(e));
  }
}

Future<CastVoteResult> _cast(
  TournamentVotingService service,
  VotingKey key,
  String candidateUid,
) =>
    service.castVote(
      tournamentId: key.tournamentId,
      categoryId: key.categoryId,
      candidateUid: candidateUid,
    );
