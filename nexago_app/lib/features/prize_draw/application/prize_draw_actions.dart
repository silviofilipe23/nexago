import '../../../core/errors/friendly_error_message.dart';
import '../domain/prize_draw_entry.dart';
import '../domain/prize_draw_labels.dart';
import '../domain/prize_draw_repository.dart';

/// Resposta para a tela depois de entrar/sair: a frase do snackbar e se ela
/// é de erro.
class PrizeDrawFeedback {
  const PrizeDrawFeedback(this.message, {this.isError = false});

  final String message;
  final bool isError;
}

/// Entrar e sair dos brindes pelas callables, traduzindo a resposta.
class PrizeDrawActions {
  const PrizeDrawActions(this._service);

  final PrizeDrawService _service;

  Future<PrizeDrawFeedback> join({
    required String tournamentId,
    required List<String> prizeIds,
    Map<String, List<String>> declaredRequirementIds = const {},
    String? instagramHandle,
  }) async {
    try {
      final result = await _service.join(
        tournamentId: tournamentId,
        prizeIds: prizeIds,
        declaredRequirementIds: declaredRequirementIds,
        instagramHandle: instagramHandle,
      );
      return joinFeedback(result);
    } on Exception catch (error) {
      return PrizeDrawFeedback(
        friendlyErrorMessage(
          error,
          action: 'Não foi possível entrar no brinde',
          logReason: 'prize_draw_join',
        ),
        isError: true,
      );
    }
  }

  Future<PrizeDrawFeedback> leave({
    required String tournamentId,
    required String prizeId,
  }) async {
    try {
      await _service.leave(tournamentId: tournamentId, prizeId: prizeId);
      return const PrizeDrawFeedback('Você saiu deste brinde.');
    } on Exception catch (error) {
      return PrizeDrawFeedback(
        friendlyErrorMessage(
          error,
          action: 'Não foi possível sair do brinde',
          logReason: 'prize_draw_leave',
        ),
        isError: true,
      );
    }
  }
}

/// Frase do resultado do `joinPrizeDraw`: a primeira recusa explica o porquê.
PrizeDrawFeedback joinFeedback(JoinPrizeDrawResult result) {
  final number = formatLuckyNumber(result.luckyNumber);
  if (result.rejected.isNotEmpty) {
    final reason = rejectionMessage(result.rejected.first.reason);
    final prefix = result.joined.isEmpty
        ? ''
        : 'Você entrou em ${result.joined.length} '
            '${result.joined.length == 1 ? 'brinde' : 'brindes'}. ';
    return PrizeDrawFeedback('$prefix$reason', isError: result.joined.isEmpty);
  }
  final count = result.joined.length;
  final what = count == 1 ? 'no brinde' : 'em $count brindes';
  return PrizeDrawFeedback('Você está $what. Seu número da sorte é $number.');
}
