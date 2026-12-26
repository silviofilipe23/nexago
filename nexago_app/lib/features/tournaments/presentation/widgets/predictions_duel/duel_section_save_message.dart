import '../../../../../core/errors/friendly_error_message.dart';
import '../../../data/predictions/tournament_predictions_repository.dart';

/// O aviso de palpite que não gravou.
///
/// A recusa do servidor chega embrulhada pelo repositório: ele guarda o código
/// e a frase escrita para o atleta, que nem sempre tem ponto final.
String duelSaveFailureMessage(Object error) {
  const action = 'Não foi possível salvar o palpite';
  if (error is TournamentPredictionsRepositoryException) {
    final reason = friendlyFirebaseErrorReason(
      code: error.code ?? '',
      message: _asSentence(error.message),
    );
    if (reason != null) return '$action. $reason';
  }
  return friendlyErrorMessage(
    error,
    action: action,
    logReason: 'torneio:salvar-palpite',
  );
}

String _asSentence(String text) {
  final trimmed = text.trim();
  return RegExp(r'[.!?]$').hasMatch(trimmed) ? trimmed : '$trimmed.';
}
