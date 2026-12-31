import 'package:flutter/foundation.dart';

import '../../../../core/formatting/app_currency_format.dart';
import '../registration_partner_seat/partner_seat_person.dart';
import '../substitution_journey_logic.dart';
import '../tournament_discovery_models.dart';
import 'partner_swap_roster.dart';

/// Como está o dinheiro da inscrição.
enum PartnerSwapPayment {
  free,
  paid,

  /// Só parte da inscrição foi paga.
  partial,
  unpaid;

  factory PartnerSwapPayment.of(MyTournamentRegistration? registration) {
    if (registration == null) return unpaid;
    if (registration.isPaid) {
      return (registration.category?.entryFee ?? 0) > 0 ? paid : free;
    }
    if (registration.hasPartialPayment) return partial;
    return (registration.category?.entryFee ?? 0) > 0 ? unpaid : free;
  }
}

/// Os textos da troca, do convite ao desfecho.
@immutable
class PartnerSwapCopy {
  const PartnerSwapCopy({
    required this.leaving,
    required this.staying,
    required this.myUid,
    required this.isTeam,
    required this.payment,
    this.entering,
    this.teamName,
    this.entryFee = 0,
    this.seats = 2,
  });

  factory PartnerSwapCopy.of(
    MyTournamentRegistration? registration, {
    required PartnerSwapRoster roster,
    required PartnerSeatPerson leaving,
    PartnerSeatPerson? entering,
  }) => PartnerSwapCopy(
    leaving: leaving,
    entering: entering,
    staying: [
      for (final person in roster.without(leaving.userId))
        if (person.userId != entering?.userId) person,
    ],
    myUid: roster.myUid,
    isTeam: roster.isTeam,
    teamName: roster.teamName,
    payment: PartnerSwapPayment.of(registration),
    entryFee: registration?.category?.entryFee ?? 0,
    seats: registration?.teamSize ?? 2,
  );

  final PartnerSeatPerson leaving;
  final PartnerSeatPerson? entering;

  /// Quem segue na inscrição. Pode vir vazio: quem trocou a própria vaga deixa
  /// de ver a inscrição depois do aceite.
  final List<PartnerSeatPerson> staying;
  final String myUid;
  final bool isTeam;
  final String? teamName;
  final PartnerSwapPayment payment;
  final double entryFee;
  final int seats;

  /// Quem está com o aparelho dá o próprio lugar.
  bool get isMyOwnSeat => leaving.userId == myUid;

  String get unit => isTeam ? 'equipe' : 'dupla';
  String get header => 'Trocar na $unit';
  String get _out => leaving.firstName;
  String get _in => entering?.firstName ?? kPartnerSwapUnknownName;

  /// Quem não está nesta tela e ainda vai saber da troca.
  String get _other =>
      isMyOwnSeat ? staying.firstOrNull?.firstName ?? 'a $unit' : _out;

  /// [_other] no começo da frase: "A dupla".
  String get _otherFirst => _other[0].toUpperCase() + _other.substring(1);

  /// "Areia Braba", ou o nome de quem fica.
  String get stayingLabel =>
      isTeam ? teamName ?? 'Equipe' : staying.firstOrNull?.firstName ?? 'Dupla';

  // ── escolher ──
  static List<String> pointTitle(PartnerSwapRoster roster) => [
    'Quem sai',
    'da ${roster.unitName}?',
  ];
  static const String pointCall = 'Toque em quem não vai jogar';
  static const String pointNote =
      'Depois você escolhe quem entra. '
      'A vaga e o pagamento da equipe continuam.';

  static const String searchCall = 'Busque quem entra';
  static const String searchNote =
      'A pessoa precisa ter conta no app e caber nesta categoria.';
  static const String searchAgain = 'Para trocar, busque outro nome.';

  List<String> get title {
    if (entering == null) {
      return [
        'Quem entra',
        isMyOwnSeat ? 'no seu lugar?' : 'no lugar de $_out?',
      ];
    }
    return isMyOwnSeat && staying.isNotEmpty
        ? ['$_in joga', 'com $stayingLabel']
        : ['Sai $_out,', 'entra $_in'];
  }

  String get searchTitle {
    final seat = isMyOwnSeat ? 'seu lugar' : 'lugar de $_out';
    return entering == null
        ? 'Quem entra no $seat?'
        : 'Buscar outra pessoa no $seat';
  }

  String get leavingPlate => isMyOwnSeat ? 'Você sai' : '$_out sai';

  /// O atalho que troca quem sai.
  String get otherLeaves {
    if (isTeam) return 'Trocar quem sai';
    return isMyOwnSeat ? 'Quem sai é $stayingLabel' : 'Quem sai sou eu';
  }

  String get promise => switch (payment) {
    PartnerSwapPayment.paid =>
      'Vaga e pagamento continuam. Dá para trocar até as chaves saírem.',
    _ => 'A vaga continua. Dá para trocar até as chaves saírem.',
  };

  String get invite => 'Convidar $_in';
  static const String inviteTerm =
      'A troca só vale com o aceite, em até 48 horas';
  static const String sending = 'Enviando o convite';
  static const String sendingNote = 'Só um instante';
  static const String chooseAnother = 'Escolher outra pessoa';
  static const String sendFailed =
      'O convite não saiu. Confira a internet e tente de novo.';

  String get silence => '$_otherFirst só recebe aviso quando $_in aceitar';

  /// `null` quando não há dinheiro em jogo.
  String? get money => switch (payment) {
    PartnerSwapPayment.free => null,
    PartnerSwapPayment.paid => '${formatBRL(entryFee)} pagos. $settlement',
    PartnerSwapPayment.partial => 'Já tem parte paga. O resto segue em aberto',
    PartnerSwapPayment.unpaid => '$_share passa para $_in',
  };

  /// O dinheiro muda de mão fora do app.
  String get settlement => 'O acerto com $_other é entre vocês';

  String get _share {
    final amount = formatBRL(entryFee / (seats < 1 ? 1 : seats));
    return isMyOwnSeat ? 'A sua parte, $amount,' : 'A parte de $_out, $amount,';
  }

  // ── motivo ──
  String get reasonTitle =>
      isMyOwnSeat ? 'Por que você sai?' : 'Por que $_out sai?';
  static const String reasonDestination =
      'Vai para o organizador quando a troca se completar.';
  static String reasonRow(String? reason, {required bool hasNote}) {
    final label = substitutionReasonLabels[reason];
    if (label != null) return 'Motivo: $label';
    return hasNote ? 'Recado escrito' : 'Dizer o motivo';
  }

  // ── esperar ──
  String get waitingTitle => 'Falta $_in aceitar';
  String get currentUnit {
    if (isTeam) return stayingLabel;
    return staying.isEmpty ? _out : '${staying.first.firstName} e $_out';
  }

  String get currentNote => isTeam || staying.isEmpty
      ? 'segue com $_out\npor enquanto'
      : 'seguem na dupla\npor enquanto';
  String get waitingMoney => switch (payment) {
    PartnerSwapPayment.free => 'A vaga continua a mesma',
    PartnerSwapPayment.paid =>
      '${formatBRL(entryFee)} pagos, ninguém paga de novo no app. $settlement.',
    PartnerSwapPayment.partial =>
      'A parte já paga continua valendo. O resto segue em aberto.',
    PartnerSwapPayment.unpaid =>
      '$_share passa para $_in quando a troca valer.',
  };
  String get canLeave => 'Pode sair: o app avisa quando $_in aceitar';
  String get remind => 'Lembrar $_in';
  static const String message = 'Mandar mensagem';
  static const String cancel = 'Cancelar troca';
  static const String cancelTitle = 'Cancelar a troca?';
  static const String keep = 'Manter convite';
  String get cancelNote {
    final stays = isTeam || staying.isEmpty
        ? '$_out segue na $unit'
        : '$currentUnit seguem na dupla';
    final seat = payment == PartnerSwapPayment.paid ? 'paga' : 'mantida';
    return 'O convite de $_in deixa de valer. $stays, com a vaga $seat.';
  }

  /// "Ainda não abriu o convite", "Viu o convite há 25 min".
  static String viewedLabel(DateTime? viewedAt, DateTime now) {
    if (viewedAt == null) return 'Ainda não abriu o convite';
    final elapsed = now.difference(viewedAt);
    if (elapsed.inMinutes < 1) return 'Viu o convite agora';
    if (elapsed.inHours < 1) return 'Viu o convite há ${elapsed.inMinutes} min';
    final hours = elapsed.inHours;
    return 'Viu o convite há $hours ${hours == 1 ? 'hora' : 'horas'}';
  }

  /// O servidor aceita um lembrete a cada seis horas.
  static const Duration reminderPause = Duration(hours: 6);

  /// "Outro em 6 horas"; `null` quando já dá para lembrar de novo.
  static String? reminderWait(DateTime? lastReminderAt, DateTime now) {
    if (lastReminderAt == null) return null;
    final left = reminderPause - now.difference(lastReminderAt);
    if (left <= Duration.zero) return null;
    final hours = (left.inMinutes / 60).ceil().clamp(1, reminderPause.inHours);
    return 'Outro em $hours ${hours == 1 ? 'hora' : 'horas'}';
  }

  // ── desfechos ──
  List<String> get doneTitle {
    if (isTeam) return ['$_in entrou', 'na ${teamName ?? unit}'];
    return staying.isEmpty
        ? ['$_in entrou', isMyOwnSeat ? 'no seu lugar' : 'no lugar de $_out']
        : ['Agora é', '$stayingLabel e $_in'];
  }

  String get doneSeat => payment == PartnerSwapPayment.paid
      ? 'Vaga e pagamento mantidos'
      : 'Vaga mantida';
  String get doneNotice => '$_otherFirst e o organizador receberam o aviso';
  String? get doneMoney => switch (payment) {
    PartnerSwapPayment.free => null,
    PartnerSwapPayment.unpaid => '$_share agora é de $_in',
    // Não se sabe aqui quem pagou: o acerto pode nem existir.
    PartnerSwapPayment.partial => 'O que falta pagar segue em aberto',
    _ => settlement,
  };
  String get messageEntering => 'Mandar mensagem para $_in';

  List<String> get declinedTitle => ['$_in não', 'aceitou'];
  static const List<String> expiredTitle = ['O convite', 'venceu'];
  static const List<String> cancelledTitle = ['A troca foi', 'cancelada'];
  String get keptNote {
    final who = isMyOwnSeat ? 'Você segue' : '$_out segue';
    return '$who na $unit. $doneSeat';
  }

  String get inviteAgain => 'Convidar $_in de novo';
}

/// Os textos de quando a inscrição não aceita troca.
@immutable
class PartnerSwapBlockCopy {
  const PartnerSwapBlockCopy._(this.title, this.note);

  factory PartnerSwapBlockCopy.of(PartnerSwapBlock block) => switch (block) {
    PartnerSwapBlock.bracketPublished => const PartnerSwapBlockCopy._([
      'As chaves já',
      'foram publicadas',
    ], 'Com as chaves publicadas, a troca não é mais feita pelo app.'),
    PartnerSwapBlock.openSeat => const PartnerSwapBlockCopy._([
      'Ainda há um',
      'lugar aberto',
    ], 'Complete a inscrição com um convite antes de trocar alguém.'),
    PartnerSwapBlock.notCaptain => const PartnerSwapBlockCopy._([
      'A troca é com',
      'quem criou a equipe',
    ], 'Peça a troca para quem inscreveu a equipe.'),
    PartnerSwapBlock.unavailable => const PartnerSwapBlockCopy._([
      'Esta inscrição',
      'não tem troca',
    ], 'Aqui não há outra pessoa para entrar no lugar.'),
  };

  final List<String> title;
  final String note;
}
