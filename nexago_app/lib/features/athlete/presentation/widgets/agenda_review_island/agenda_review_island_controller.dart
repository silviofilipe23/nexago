import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/arena_review.dart';

/// Em que pé está o convite de avaliação na Agenda.
enum AgendaReviewIslandPhase {
  /// À espera da nota.
  invite,

  /// Nota dada: a tela "Avaliar a arena" está abrindo ou aberta.
  opened,

  /// "Convite dispensado", com o Desfazer correndo.
  dismissed,

  /// "Avaliação enviada".
  sent,

  /// Acabou por aqui.
  gone,
}

/// O estado da ilha, preso à página da Agenda.
///
/// Só uma reserva por vez, e só uma por montagem da página: avaliada ou
/// dispensada, a seguinte da fila NÃO entra no lugar na hora (o atleta acabou
/// de responder). Ela aparece quando a Agenda for montada de novo, com um
/// controlador novo.
class AgendaReviewIslandController extends ChangeNotifier {
  AgendaReviewIslandController({required this.onDismissed});

  /// Quanto o "Desfazer" espera antes de a dispensa valer.
  static const Duration undoWindow = Duration(seconds: 6);

  /// Quanto a confirmação do envio fica na tela.
  static const Duration sentWindow = Duration(seconds: 4);

  /// A dispensa valeu: é aqui que ela se grava, nunca antes. Desfazer não
  /// precisa apagar nada.
  final ValueChanged<String> onDismissed;

  AgendaReviewIslandPhase _phase = AgendaReviewIslandPhase.invite;
  PendingArenaReview? _review;
  int? _rating;
  Timer? _timer;

  AgendaReviewIslandPhase get phase => _phase;
  PendingArenaReview? get review => _review;

  /// Nota fixada, enquanto a tela de avaliar abre.
  int? get rating => _rating;

  bool get visible => _review != null && _phase != AgendaReviewIslandPhase.gone;

  /// A reserva que o app tem para avaliar agora. Só troca o convite em
  /// repouso; depois do primeiro gesto a ilha é daquela reserva.
  void offer(PendingArenaReview? next) {
    if (_phase != AgendaReviewIslandPhase.invite || next == _review) return;
    _review = next;
    notifyListeners();
  }

  /// Estrela escolhida.
  void rate(int rating) {
    if (!visible || _phase != AgendaReviewIslandPhase.invite) return;
    _rating = rating;
    _go(AgendaReviewIslandPhase.opened);
  }

  /// Voltou da tela de avaliar sem enviar.
  void cameBack() {
    if (_phase != AgendaReviewIslandPhase.opened) return;
    _rating = null;
    _go(AgendaReviewIslandPhase.invite);
  }

  void confirmSent() {
    if (!visible || _phase == AgendaReviewIslandPhase.sent) return;
    _go(AgendaReviewIslandPhase.sent, then: _end, after: sentWindow);
  }

  void dismiss() {
    if (!visible || _phase != AgendaReviewIslandPhase.invite) return;
    _go(AgendaReviewIslandPhase.dismissed, then: _commit, after: undoWindow);
  }

  void undo() {
    if (_phase != AgendaReviewIslandPhase.dismissed) return;
    _go(AgendaReviewIslandPhase.invite);
  }

  /// Saiu da Agenda (outra aba, outro app): o recado que estava na tela acaba
  /// e a dispensa em aberto passa a valer.
  void settle() {
    switch (_phase) {
      case AgendaReviewIslandPhase.dismissed:
        _commit();
      case AgendaReviewIslandPhase.sent:
        _end();
      case AgendaReviewIslandPhase.invite ||
          AgendaReviewIslandPhase.opened ||
          AgendaReviewIslandPhase.gone:
    }
  }

  /// A dispensa ainda em aberto, para a página gravar ao se desmontar (aí não
  /// há mais tela para avisar).
  String? takeDismissal() {
    if (_phase != AgendaReviewIslandPhase.dismissed) return null;
    _timer?.cancel();
    _phase = AgendaReviewIslandPhase.gone;
    return _review?.bookingId;
  }

  void _commit() {
    final id = _review?.bookingId;
    _end();
    if (id != null) onDismissed(id);
  }

  void _end() => _go(AgendaReviewIslandPhase.gone);

  void _go(
    AgendaReviewIslandPhase phase, {
    VoidCallback? then,
    Duration after = Duration.zero,
  }) {
    _timer?.cancel();
    _timer = then == null ? null : Timer(after, then);
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
