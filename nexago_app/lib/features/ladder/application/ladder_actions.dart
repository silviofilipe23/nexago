import '../../../core/errors/friendly_error_message.dart';
import '../domain/ladder_group.dart';
import '../domain/ladder_repository.dart';

/// Frase do snackbar depois de uma ação, e se ela é de erro.
class LadderFeedback {
  const LadderFeedback(this.message, {this.isError = false});

  final String message;
  final bool isError;
}

/// As ações do atleta no grupo, traduzindo a resposta da callable. A frase
/// de regra de negócio do servidor ("A rodada deste grupo já fechou.")
/// aparece como veio.
class LadderActions {
  const LadderActions(this._service);

  final LadderService _service;

  Future<LadderFeedback> _run(
    Future<void> Function() action, {
    required String success,
    required String failure,
    required String logReason,
  }) async {
    try {
      await action();
      return LadderFeedback(success);
    } on Exception catch (error) {
      return LadderFeedback(
        friendlyErrorMessage(error, action: failure, logReason: logReason),
        isError: true,
      );
    }
  }

  Future<LadderFeedback> join({
    required String ladderId,
    required String divisionId,
  }) =>
      _run(
        () => _service.join(ladderId: ladderId, divisionId: divisionId),
        success: 'Você entrou na liga, no fim da lista.',
        failure: 'Não foi possível entrar na liga',
        logReason: 'ladder_join',
      );

  Future<LadderFeedback> proposeDate({
    required String ladderId,
    required String groupId,
    required DateTime startsAt,
    required String place,
  }) =>
      _run(
        () => _service.proposeDate(
          ladderId: ladderId,
          groupId: groupId,
          startsAt: startsAt,
          place: place,
        ),
        success: 'Proposta enviada. O grupo foi avisado.',
        failure: 'Não foi possível propor a data',
        logReason: 'ladder_propose_date',
      );

  Future<LadderFeedback> answerProposal({
    required String ladderId,
    required String groupId,
    required String proposalId,
    required LadderAnswer answer,
  }) =>
      _run(
        () => _service.answerProposal(
          ladderId: ladderId,
          groupId: groupId,
          proposalId: proposalId,
          answer: answer,
        ),
        success: answer == LadderAnswer.yes
            ? 'Você aceitou a data.'
            : 'Resposta enviada: você não pode nessa data.',
        failure: 'Não foi possível responder',
        logReason: 'ladder_answer_proposal',
      );

  Future<LadderFeedback> fixDate({
    required String ladderId,
    required String groupId,
    required String proposalId,
  }) =>
      _run(
        () => _service.fixDate(
          ladderId: ladderId,
          groupId: groupId,
          proposalId: proposalId,
        ),
        success: 'Data fixada. O grupo foi avisado.',
        failure: 'Não foi possível fixar a data',
        logReason: 'ladder_fix_date',
      );

  Future<LadderFeedback> reportResult({
    required String ladderId,
    required String groupId,
    required List<Map<String, Object?>> games,
  }) =>
      _run(
        () => _service.reportResult(
          ladderId: ladderId,
          groupId: groupId,
          games: games,
        ),
        success: 'Placar lançado. O grupo tem 24h para conferir.',
        failure: 'Não foi possível lançar o placar',
        logReason: 'ladder_report_result',
      );

  Future<LadderFeedback> contestResult({
    required String ladderId,
    required String groupId,
    required String reason,
  }) =>
      _run(
        () => _service.contestResult(
          ladderId: ladderId,
          groupId: groupId,
          reason: reason,
        ),
        success: 'Contestação enviada ao organizador.',
        failure: 'Não foi possível contestar',
        logReason: 'ladder_contest_result',
      );

  Future<LadderFeedback> reportTiebreak({
    required String ladderId,
    required String groupId,
    required List<String> order,
  }) =>
      _run(
        () => _service.reportTiebreak(
          ladderId: ladderId,
          groupId: groupId,
          order: order,
        ),
        success: 'Desempate registrado.',
        failure: 'Não foi possível registrar o desempate',
        logReason: 'ladder_report_tiebreak',
      );
}
