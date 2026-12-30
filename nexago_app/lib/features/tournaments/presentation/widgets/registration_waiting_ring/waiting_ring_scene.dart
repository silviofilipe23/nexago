import 'package:flutter/foundation.dart';

import '../../../domain/registration_spot/registration_spot.dart';
import '../../../domain/registration_waiting_ring/waiting_ring_copy.dart';
import '../registration_spot/registration_spot_view.dart';

/// O que está aberto no pé da vaga, no lugar dos passos.
enum WaitingRingPanel { none, confirm, error }

/// Tudo o que a tela de espera mostra agora.
@immutable
class WaitingRingScene {
  const WaitingRingScene({
    required this.tournament,
    required this.categoryName,
    required this.athlete,
    required this.copy,
    this.guestPhotoUrl,
    this.panel = WaitingRingPanel.none,
    this.errorMessage,
    this.isBusy = false,
    this.guaranteeTotal,
  });

  final SpotTournament tournament;
  final String categoryName;

  /// Quem está esperando.
  final RegistrationSpotSeat athlete;
  final WaitingRingCopy copy;

  /// A foto de quem foi convidado; `null` mostra as iniciais.
  final String? guestPhotoUrl;
  final WaitingRingPanel panel;

  /// Por que o cancelamento não foi, com o painel de erro.
  final String? errorMessage;

  /// O cancelamento está a caminho: tudo travado.
  final bool isBusy;

  /// O valor integral, para quem pode garantir a vaga já.
  final String? guaranteeTotal;

  bool get isPanelOpen => panel != WaitingRingPanel.none;
  bool get isConfirming => panel == WaitingRingPanel.confirm;
  bool get isLow => copy.stage.isWaiting && (copy.time?.isLow ?? false);
}

/// O que se pode fazer na espera.
@immutable
class WaitingRingActions {
  const WaitingRingActions({
    required this.onExit,
    required this.onAskCancel,
    required this.onKeep,
    required this.onCancel,
    required this.onChooseAnother,
    required this.onGuarantee,
    required this.onMessage,
  });

  /// Sai para o torneio; o convite segue de pé.
  final VoidCallback onExit;

  /// Abre a confirmação dentro da vaga.
  final VoidCallback onAskCancel;

  /// Fecha a confirmação ou o erro, sem cancelar.
  final VoidCallback onKeep;
  final VoidCallback onCancel;
  final VoidCallback onChooseAnother;
  final VoidCallback onGuarantee;
  final VoidCallback onMessage;
}
