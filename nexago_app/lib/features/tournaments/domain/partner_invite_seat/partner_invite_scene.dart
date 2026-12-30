import '../registration_spot/registration_spot.dart';
import '../registration_waiting_ring/waiting_ring_time.dart';
import 'partner_invite_copy.dart';
import 'partner_invite_ending.dart';

/// Os momentos da tela do convite.
enum PartnerInviteStage {
  /// Esperando a resposta de quem foi convidado.
  invite,

  /// O termo aberto, com o disco encostado no lugar.
  term,

  /// O aceite a caminho do servidor.
  joining,

  /// Aceito.
  joined,

  /// A confirmação de recusar aberta.
  refusing,

  /// O convite não vale mais.
  gone,
}

/// Um erro na própria tela: o que houve e o que continua valendo.
typedef PartnerInviteError = ({String message, String note});

/// Tudo que a tela do convite desenha num instante.
class PartnerInviteScene {
  const PartnerInviteScene({
    required this.stage,
    required this.copy,
    required this.time,
    required this.inviter,
    required this.invitee,
    this.coverUrl,
    this.sport = '',
    this.missing = const [],
    this.profileLabel,
    this.error,
    this.goneReason,
    this.ending,
    this.isBusy = false,
    this.isTermChecked = false,
    this.isTermAsked = false,
  });

  final PartnerInviteStage stage;
  final PartnerInviteCopy copy;
  final WaitingRingTime time;

  /// Quem convidou e quem está com o aparelho.
  final RegistrationSpotSeat inviter;
  final RegistrationSpotSeat invitee;

  final String? coverUrl;
  final String sport;

  /// O que falta no perfil para poder aceitar.
  final List<String> missing;

  /// O botão que leva a completar o perfil; `null` com o perfil em dia.
  final String? profileLabel;
  final PartnerInviteError? error;
  final PartnerInviteGone? goneReason;
  final PartnerInviteEnding? ending;

  /// A resposta de quem foi convidado está a caminho do servidor.
  final bool isBusy;
  final bool isTermChecked;

  /// Tentou seguir sem marcar o termo.
  final bool isTermAsked;

  bool get isBlocked => profileLabel != null;
  bool get isInvite => stage == PartnerInviteStage.invite;
  bool get isJoined => stage == PartnerInviteStage.joined;
  bool get isGone => stage == PartnerInviteStage.gone;

  /// Poucas horas para responder.
  bool get isLow => !isGone && !isJoined && time.isLow;

  /// O tempo na plaquinha do lugar; `null` quando ela não aparece.
  String? get plate => switch (stage) {
    PartnerInviteStage.joining || PartnerInviteStage.joined => null,
    PartnerInviteStage.gone =>
      goneReason == PartnerInviteGone.expired ? 'expirou' : null,
    _ => time.label,
  };

  String get actionLabel {
    if (isGone) return 'Ver o torneio';
    if (ending case final ending?) return ending.actionLabel;
    if (profileLabel case final label?) return label;
    return error == null ? copy.acceptLabel : 'Tentar de novo';
  }
}
