import '../../../../core/profiles/app_user_profile.dart';
import '../registration_partner_seat/partner_seat_copy.dart';
import '../registration_partner_seat/partner_seat_person.dart';
import 'waiting_ring_time.dart';

/// Em que pé está o convite.
enum WaitingRingStage {
  waiting,
  accepted,
  declined,
  cancelled,
  expired,

  /// Saiu do ar e não dá para saber por quê.
  unavailable;

  bool get isWaiting => this == waiting;
  bool get isAccepted => this == accepted;

  /// O lugar voltou a ficar aberto.
  bool get isGone => !isWaiting && !isAccepted;
}

/// O ícone de um aviso embaixo da vaga.
enum WaitingRingNoticeKind { spot, sent, leave }

typedef WaitingRingNotice = ({WaitingRingNoticeKind kind, String text});
typedef WaitingRingStep = ({String title, String note});

/// As frases da espera. Nenhuma presume o gênero de quem foi convidado, e a
/// que fala da vaga só a dá por guardada quando a inscrição já existe.
class WaitingRingCopy {
  const WaitingRingCopy({
    required this.stage,
    required String guestName,
    required this.reservation,
    required this.requiresFormedPair,
    required this.requiresUniform,
    required this.shareLabel,
    this.isTeam = false,
    this.time,
  }) : _guestName = guestName;

  final WaitingRingStage stage;
  final String _guestName;
  final PartnerSeatReservation reservation;
  final bool requiresFormedPair;
  final bool requiresUniform;

  /// Elenco de três ou mais: o aceite põe alguém na equipe, não a fecha.
  final bool isTeam;

  /// "R$ 90,00": a parte de cada um. `null` quando não há o que pagar.
  final String? shareLabel;

  /// `null` só quando a tela não sabe do convite.
  final WaitingRingTime? time;

  static const String leave = 'Continuar no app';
  static const String cancel = 'Cancelar convite';
  static const String cancelling = 'Cancelando';
  static const String keep = 'Manter convite';
  static const String back = 'Voltar';
  static const String retry = 'Tentar de novo';
  static const String chooseAnother = 'Escolher outra pessoa';
  static const String release = 'Solte para cancelar';
  static const String expiredPlate = 'expirou';
  static const String guarantee = 'Garantir vaga pagando o valor integral';
  static const String cancelFailed =
      'Não foi possível cancelar o convite. Tente novamente.';

  /// Acima disto o rótulo do tempo já diz tudo sozinho.
  static const int _longLabel = 9;

  String get _unit => isTeam ? 'equipe' : 'dupla';
  String get step => 'Aguardando a $_unit';

  bool get _hasName => _guestName.trim().isNotEmpty;
  bool get _hasSpot => reservation != PartnerSeatReservation.none;

  String get guestName => _hasName ? _guestName.trim() : 'Sua $_unit';
  String get guestInitials =>
      _hasName ? initialsFromDisplayName(_guestName) : '?';
  String get _first =>
      _hasName ? partnerSeatFirstName(_guestName) : 'sua $_unit';
  String get _firstAtStart => _hasName ? _first : 'Sua $_unit';

  String get title => switch (stage) {
    WaitingRingStage.waiting ||
    WaitingRingStage.accepted => 'Falta $_first aceitar',
    WaitingRingStage.declined => '$_firstAtStart não aceitou',
    WaitingRingStage.cancelled => 'Convite cancelado',
    WaitingRingStage.expired => 'O convite expirou',
    WaitingRingStage.unavailable => 'Convite indisponível',
  };

  /// O que já se sabe da vaga; `null` quando ela ainda não existe.
  String? get badge => switch (reservation) {
    PartnerSeatReservation.none => null,
    PartnerSeatReservation.held => 'Vaga guardada',
    PartnerSeatReservation.paid => 'Vaga paga',
  };

  /// O nome embaixo do segundo lugar.
  String get guestCaption => switch (stage) {
    WaitingRingStage.waiting || WaitingRingStage.accepted => guestName,
    _ => 'Lugar aberto',
  };

  /// O disco de quem foi convidado, para o leitor de tela.
  String get guestJoined =>
      isTeam ? '$guestName, no elenco' : '$guestName, na dupla';
  String get guestRemoval => 'Cancelar o convite para $guestName';

  /// O que está escrito na plaquinha do anel.
  String? get plate => switch (stage) {
    WaitingRingStage.waiting => time?.label,
    WaitingRingStage.expired => expiredPlate,
    _ => null,
  };

  String get plateSpoken => stage == WaitingRingStage.expired
      ? 'O convite expirou'
      : 'O convite vale mais ${time?.label ?? ''}';

  List<WaitingRingStep> get steps => stage.isAccepted
      ? [
          (title: 'Convite', note: 'aceito'),
          (title: 'Aceite', note: _acceptedNote),
          (title: _nextStep, note: 'abre agora'),
        ]
      : [
          (title: 'Convite', note: _validity),
          (title: 'Aceite', note: _acceptance),
          _payment,
        ];

  String get _validity {
    final label = time?.label ?? '';
    return label.length > _longLabel ? label : 'vale $label';
  }

  String get _acceptedNote {
    if (isTeam) return 'entrou no elenco';
    return _hasSpot ? 'dupla fechada' : 'a vaga nasceu';
  }

  String get _acceptance {
    if (isTeam) return 'entra no elenco';
    if (_hasSpot) return 'fecha a dupla';
    return requiresFormedPair ? 'confirma a vaga' : 'a vaga nasce';
  }

  WaitingRingStep get _payment {
    final share = shareLabel;
    if (share != null) return (title: 'Pagamento', note: '$share cada');
    return reservation == PartnerSeatReservation.paid
        ? (title: 'Pagamento', note: 'já feito')
        : (title: 'Inscrição', note: 'gratuita');
  }

  String get _nextStep {
    if (requiresUniform) return 'Uniforme';
    return shareLabel == null ? 'Inscrição' : 'Pagamento';
  }

  List<WaitingRingNotice> get notices {
    final sent = time?.sentLabel;
    return [
      if (requiresFormedPair && !_hasSpot)
        (
          kind: WaitingRingNoticeKind.spot,
          text: 'A vaga só é confirmada quando $_first aceitar',
        ),
      (
        kind: WaitingRingNoticeKind.sent,
        text: sent == null
            ? 'Avisamos $_first no app e no celular'
            : 'Avisamos $_first $sent, no app e no celular',
      ),
      (
        kind: WaitingRingNoticeKind.leave,
        text: 'Pode sair: o app avisa quando $_first aceitar',
      ),
    ];
  }

  String get messageLabel => 'Avisar $_first por mensagem';

  String get cancelQuestion => 'Cancelar o convite para $_first?';
  String get cancelNote => _hasSpot
      ? 'Só o convite é cancelado: a vaga continua guardada. Você volta para '
            'a escolha da $_unit.'
      : 'Você volta para a escolha da $_unit. A inscrição ainda não foi '
            'criada, então nada é perdido.';

  String get doneTitle => '$_firstAtStart aceitou';
  String get doneNote {
    final news = isTeam ? 'Convite aceito.' : 'Dupla fechada.';
    if (requiresUniform) return '$news O uniforme abre agora.';
    return shareLabel == null
        ? '$news A inscrição abre agora.'
        : '$news O pagamento abre agora.';
  }

  /// O que aconteceu e o que fazer, quando o convite saiu do ar.
  (String, String) get goneNotes => stage == WaitingRingStage.expired
      ? (
          '$_firstAtStart não respondeu a tempo.',
          'Convide de novo, ou outra pessoa.',
        )
      : (
          _hasSpot ? 'A vaga continua guardada.' : 'Nada foi cobrado.',
          'Convide outra pessoa para a $_unit.',
        );

  String guaranteeNote(String total) => '$total e sua $_unit entra sem taxa';
}

/// O texto pronto de "Avisar por mensagem". Sem link: o convite já está no app
/// de quem foi convidado.
String waitingRingShareMessage(String tournamentName) =>
    'Te chamei para jogar o ${tournamentName.trim()} comigo. Abre o nexaGO e '
    'aceita o convite.';
