import '../registration_partner_seat/partner_seat_person.dart';
import '../tournament_detail_model.dart';
import '../tournament_discovery_models.dart';
import '../tournament_partner_invite.dart';
import '../tournament_partner_invite_ui_logic.dart';
import '../tournament_registration_logic.dart';

/// O que se aceita: formar uma dupla, entrar numa equipe ou na vaga de alguém.
enum PartnerInviteKind { pair, team, substitution }

/// Por que o convite não vale mais.
enum PartnerInviteGone { refused, expired, unavailable }

/// O bloco da parte de quem foi convidado.
typedef PartnerInviteMoney = ({
  String? label,
  String? value,
  String note,
  bool isMissing,
});

/// O convite que não vale mais, em texto.
typedef PartnerInviteGoneCopy = ({
  String title,
  String header,
  String lead,
  String note,
});

/// O prazo de resposta acabou. Só vale para quem ainda espera resposta: um
/// convite aceito há três dias não "expirou".
bool isPartnerInviteOver(TournamentPartnerInvite invite, DateTime now) =>
    invite.status == 'expired' ||
    (invite.isPending && !now.isBefore(invite.expiresAt));

/// "30 min", "2 h", "1 h 30 min".
String partnerInviteMinutesLabel(int minutes) {
  const perHour = 60;
  if (minutes < perHour) return '$minutes min';
  final hours = '${minutes ~/ perHour} h';
  final rest = minutes % perHour;
  return rest == 0 ? hours : '$hours $rest min';
}

/// Os textos do convite recebido.
///
/// O que o app não sabe fica de fora: sem o torneio não há valor, prêmio nem
/// categoria, e sem a garantia da vaga ligada não há minutos.
class PartnerInviteCopy {
  const PartnerInviteCopy._({
    required this.kind,
    required this.inviter,
    required this.teamName,
    required this.replacedName,
    required this.tournamentName,
    required this.dateLabel,
    required this.place,
    required this.categoryName,
    required this.prizeLabel,
    required this.shareLabel,
    required this.isFree,
    required this.needsUniform,
    required this.hasHold,
    required this.holdMinutes,
    required this.validity,
  });

  factory PartnerInviteCopy.of(
    TournamentPartnerInvite invite, {
    required TournamentDetail? tournament,
    required TournamentCategoryOffer? category,
  }) {
    final share = category == null
        ? null
        : buildRegistrationQuote(
            entryFee: category.entryFee,
            teamSize: category.rosterSize,
          ).shareAmount;
    return PartnerInviteCopy._(
      kind: _kindOf(invite, category),
      inviter: partnerSeatFirstName(invite.inviterName),
      teamName: _filled(invite.teamName),
      replacedName: _filled(invite.replacedName),
      tournamentName: _filled(tournament?.name),
      dateLabel: tournament?.dateLabel.trim() ?? '',
      place: tournament?.location.trim() ?? '',
      categoryName: category == null
          ? null
          : partnerInviteCategoryBadge(category),
      prizeLabel: category == null ? null : partnerInvitePrizeLabel(category),
      shareLabel: category == null
          ? null
          : partnerInviteShareFeeLabel(category),
      isFree: share != null && share <= 0,
      needsUniform: category != null && categoryRequiresUniform(category),
      hasHold: tournament?.registrationHoldEnabled ?? false,
      holdMinutes: tournament?.registrationHoldMinutes ?? 0,
      validity: _validityOf(invite),
    );
  }

  final PartnerInviteKind kind;

  /// O primeiro nome de quem convidou; vazio quando o convite não o traz.
  final String inviter;
  final String? teamName;
  final String? replacedName;
  final String? tournamentName;

  /// O período inteiro do torneio: "16–17 Jan".
  final String dateLabel;
  final String place;
  final String? categoryName;
  final String? prizeLabel;

  /// "R$ 90,00" ou "Grátis"; `null` sem a categoria.
  final String? shareLabel;
  final bool isFree;
  final bool needsUniform;

  /// O torneio guarda a vaga por [holdMinutes] depois que o elenco fecha.
  final bool hasHold;
  final int holdMinutes;

  /// Horas que o convite valeu; `null` sem a data do envio.
  final int? validity;

  static const String _toConfirm = 'Premiação a confirmar';
  static const String _free = 'Nada é cobrado ao aceitar.';

  bool get isTeam => kind == PartnerInviteKind.team;
  bool get isSubstitution => kind == PartnerInviteKind.substitution;

  /// O primeiro nome de quem deixa o lugar.
  String? get _replaced => switch (replacedName) {
    final name? => partnerSeatFirstName(name),
    null => null,
  };

  String get header => switch (kind) {
    PartnerInviteKind.pair => 'Convite de dupla',
    PartnerInviteKind.team => 'Convite de equipe',
    PartnerInviteKind.substitution => 'Convite de substituição',
  };

  String get title =>
      inviter.isEmpty ? 'Chegou um convite' : '$inviter chamou você';

  /// O que se lê dentro do lugar vazio.
  String get seatLabel => switch (_replaced) {
    final name? when isSubstitution => 'Lugar de $name',
    _ => 'Seu lugar',
  };

  String get dragHint =>
      needsUniform ? 'Arraste para continuar' : 'Arraste para aceitar';

  /// A equipe quando há uma; senão a categoria.
  String? get categoryTitle => _teamTitle ?? categoryName;

  List<String> get categoryNotes => [
    if (_teamTitle != null) ?categoryName,
    if (prizeLabel case final prize?)
      prize == _toConfirm ? prize : '$prize em disputa',
    if (needsUniform) 'Pede uniforme',
  ];

  String? get _teamTitle {
    final name = teamName;
    if (name == null || kind == PartnerInviteKind.pair) return null;
    return name.toLowerCase().startsWith('equipe ') ? name : 'Equipe $name';
  }

  /// O bloco da parte; com [missing], o que falta no perfil para aceitar.
  PartnerInviteMoney money({List<String> missing = const []}) {
    if (missing.isNotEmpty) {
      return (
        label: 'Falta no seu perfil',
        value: missing.join('\n'),
        note: _noteBlocked,
        isMissing: true,
      );
    }
    if (isSubstitution) {
      return (
        label: replacedName == null ? null : 'No lugar de',
        value: replacedName,
        note: _noteSubstitution,
        isMissing: false,
      );
    }
    return (
      label: shareLabel == null ? null : 'Sua parte',
      value: shareLabel,
      note: _noteShare,
      isMissing: false,
    );
  }

  String get _noteShare {
    if (isFree) {
      return isTeam
          ? 'Ao aceitar, você já entra na equipe.'
          : 'Ao aceitar, a dupla já fica formada.';
    }
    if (shareLabel == null) return _free;
    if (!hasHold) return '$_free Depois, você paga sua parte.';
    if (isTeam) {
      return '$_free O prazo para pagar começa com a equipe completa.';
    }
    final time = partnerInviteMinutesLabel(holdMinutes);
    return '$_free Depois, $time para pagar e garantir a vaga.';
  }

  String get _noteBlocked {
    if (isSubstitution) return _noteSubstitution;
    if (isFree) return 'Depois disso, é só aceitar.';
    return shareLabel == null ? _free : 'Sua parte é $shareLabel. $_free';
  }

  String get _noteSubstitution {
    final name = _replaced;
    final what = isFree ? 'A vaga' : 'A vaga e o pagamento';
    if (name == null) {
      return 'Você entra no lugar de outra pessoa. $what '
          '${isFree ? 'passa a ser sua' : 'passam a ser seus'}.';
    }
    return '$what de $name ${isFree ? 'passa a ser sua' : 'passam a ser seus'}.';
  }

  /// O botão do convite.
  String get acceptLabel {
    if (needsUniform) return 'Continuar';
    return switch (kind) {
      PartnerInviteKind.pair => 'Aceitar e formar dupla',
      PartnerInviteKind.team => 'Aceitar e entrar na equipe',
      PartnerInviteKind.substitution => 'Aceitar e entrar na vaga',
    };
  }

  /// O botão do termo.
  String get confirmLabel => switch (kind) {
    PartnerInviteKind.pair => 'Confirmar e formar dupla',
    PartnerInviteKind.team => 'Entrar na equipe',
    PartnerInviteKind.substitution => 'Entrar na vaga',
  };

  String get joiningLabel => switch (kind) {
    PartnerInviteKind.pair => 'Formando a dupla',
    PartnerInviteKind.team => 'Entrando na equipe',
    PartnerInviteKind.substitution => 'Entrando na vaga',
  };

  String get refuseTitle =>
      inviter.isEmpty ? 'Recusar o convite?' : 'Recusar o convite de $inviter?';

  static const String refuseNote = 'Depois de recusar, não dá para desfazer.';
  static const String acceptFailed = 'Não foi possível aceitar o convite.';
  static const String refuseFailed = 'Não foi possível recusar o convite.';
  static const String stillValid =
      'O convite continua valendo. Nada foi cobrado.';
  static const String nothingCharged = 'Nada foi cobrado.';

  PartnerInviteGoneCopy gone(PartnerInviteGone reason) {
    final hours = validity;
    return (
      title: switch (reason) {
        PartnerInviteGone.refused => 'Convite recusado',
        PartnerInviteGone.expired => 'Convite expirado',
        PartnerInviteGone.unavailable => 'Convite indisponível',
      },
      header: reason == PartnerInviteGone.expired && hours != null
          ? 'Valeu por $hours horas'
          : 'Nada foi cobrado',
      lead: inviter.isEmpty
          ? 'Para jogar, peça um novo convite.'
          : 'Para jogar com $inviter, peça um novo convite.',
      note: switch (reason) {
        PartnerInviteGone.refused =>
          'Você continua livre para jogar com outra pessoa.',
        PartnerInviteGone.expired =>
          'O prazo de resposta acabou. Nada foi cobrado.',
        PartnerInviteGone.unavailable =>
          'Este convite não está mais disponível.',
      },
    );
  }

  static PartnerInviteKind _kindOf(
    TournamentPartnerInvite invite,
    TournamentCategoryOffer? category,
  ) {
    if (invite.isSubstitutionInvite) return PartnerInviteKind.substitution;
    final isTeam = invite.isTeamInvite || (category?.isTeamCategory ?? false);
    return isTeam ? PartnerInviteKind.team : PartnerInviteKind.pair;
  }

  static int? _validityOf(TournamentPartnerInvite invite) {
    if (!invite.hasCreatedAt) return null;
    final hours = (invite.expiresAt.difference(invite.createdAt).inMinutes / 60)
        .round();
    return hours > 1 ? hours : null;
  }

  static String? _filled(String? raw) {
    final text = raw?.trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
