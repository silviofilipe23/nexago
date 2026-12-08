import '../../../core/errors/friendly_error_message.dart';
import '../domain/raffle_entry.dart';
import '../domain/raffle_labels.dart';
import '../domain/raffle_repository.dart';

/// Resposta para a tela depois do "Participar": a frase do snackbar, se ela
/// é de erro e, na recusa de regra de negócio, o motivo (a tela recarrega a
/// checagem quando ele diz que um requisito mudou).
class RaffleJoinFeedback {
  const RaffleJoinFeedback(
    this.message, {
    this.isError = false,
    this.rejection,
  });

  final String message;
  final bool isError;
  final RaffleJoinRejection? rejection;
}

/// Entrar no sorteio pela callable, traduzindo a resposta.
class RaffleActions {
  const RaffleActions(this._service);

  final RaffleService _service;

  Future<RaffleJoinFeedback> join({
    required String raffleId,
    required String uid,
    List<String> declaredRequirementIds = const [],
    String? instagramHandle,
    String? ref,
  }) async {
    try {
      final result = await _service.join(
        raffleId: raffleId,
        uid: uid,
        declaredRequirementIds: declaredRequirementIds,
        instagramHandle: instagramHandle,
        ref: ref,
      );
      return raffleJoinSuccessFeedback(result);
    } on RaffleJoinException catch (error) {
      return RaffleJoinFeedback(
        error.message,
        isError: true,
        rejection: error.reason,
      );
    } on Exception catch (error) {
      return RaffleJoinFeedback(
        friendlyErrorMessage(
          error,
          action: 'Não foi possível entrar no sorteio',
          logReason: 'raffle_join',
        ),
        isError: true,
      );
    }
  }
}

RaffleJoinFeedback raffleJoinSuccessFeedback(JoinRaffleResult result) {
  final entry = result.entry;
  if (result.alreadyJoined) {
    return const RaffleJoinFeedback('Você já está neste sorteio.');
  }
  if (entry == null) {
    return const RaffleJoinFeedback('Você está participando do sorteio.');
  }
  return RaffleJoinFeedback(
    'Você está participando! Seu número da sorte é '
    '${formatRaffleLuckyNumber(entry.luckyNumber)}.',
  );
}
