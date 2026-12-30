import '../tournament_partner_invite.dart';
import 'substitution_turn_copy.dart';
import 'substitution_turn_facts.dart';
import 'substitution_turn_money.dart';
import 'substitution_turn_people.dart';
import 'substitution_turn_time.dart';

/// Para onde um botão leva.
enum SubstitutionTurnAction {
  remind,
  message,
  another,
  registration,
  tournament,

  /// O convite, para quem foi chamado responder.
  invite,
  back;

  String get label => switch (this) {
    remind => 'Enviar lembrete',
    message => 'Chamar por mensagem',
    another => 'Chamar outra pessoa',
    registration => 'Ver inscrição',
    tournament => 'Ver o torneio',
    invite => 'Ver convite',
    back => 'Voltar',
  };
}

/// O lembrete a caminho do servidor.
enum SubstitutionReminderStep { idle, sending, sent }

/// Um erro na própria tela: o que houve e o que continua valendo.
typedef SubstitutionTurnError = ({String message, String note});

/// O que só este aparelho sabe: nada aqui muda a cena.
class SubstitutionTurnProgress {
  const SubstitutionTurnProgress({
    this.reminder = SubstitutionReminderStep.idle,
    this.remindedAt,
    this.error,
    this.isAsking = false,
    this.isCancelling = false,
    this.cancelError,
    this.hasSeenAccept = false,
  });

  final SubstitutionReminderStep reminder;

  /// O lembrete que este aparelho acabou de mandar, antes de o convite
  /// voltar com a hora do servidor.
  final DateTime? remindedAt;
  final SubstitutionTurnError? error;

  /// A confirmação de cancelar está aberta.
  final bool isAsking;
  final bool isCancelling;
  final String? cancelError;

  /// O aceite chegou com a tela aberta.
  final bool hasSeenAccept;
}

enum SubstitutionTurnRowKind { spot, money, alert, departure, organizer }

/// Uma garantia, ou uma consequência do aceite.
class SubstitutionTurnRow {
  const SubstitutionTurnRow(this.kind, this.text, {this.canPay = false});

  final SubstitutionTurnRowKind kind;
  final SubstitutionTurnText text;
  final bool canPay;

  bool get isError => kind == SubstitutionTurnRowKind.alert;
}

/// Tudo que a tela da troca desenha num instante.
class SubstitutionTurnScene {
  const SubstitutionTurnScene._({
    required this.copy,
    required this.time,
    required this.progress,
    required this.rows,
    required this.primary,
    this.secondary,
    this.nextReminder,
  });

  factory SubstitutionTurnScene.of({
    required TournamentPartnerInvite invite,
    required SubstitutionTurnCast cast,
    required SubstitutionTurnFacts facts,
    required DateTime now,
    String viewerUid = '',
    SubstitutionTurnProgress progress = const SubstitutionTurnProgress(),
  }) {
    final copy = SubstitutionTurnCopy(
      stage: SubstitutionTurnStage.of(invite, now),
      cast: cast,
      facts: facts,
      invite: invite,
      now: now,
    );
    final nextAt = substitutionNextReminderAt(
      _latest(invite.lastReminderAt, progress.remindedAt),
      now,
    );
    final (primary, secondary) = _actions(copy, canRemind: nextAt == null);
    return SubstitutionTurnScene._(
      copy: copy,
      time: SubstitutionTurnTime.of(
        createdAt: invite.createdAt,
        expiresAt: invite.expiresAt,
        now: now,
        hasCreatedAt: invite.hasCreatedAt,
      ),
      progress: progress,
      rows: copy.stage.isDone
          ? _doneRows(copy, isFresh: progress.hasSeenAccept)
          : _rows(copy, viewerUid, progress.error),
      primary: primary,
      secondary: secondary,
      nextReminder: nextAt == null
          ? null
          : nextAt.isBefore(invite.expiresAt)
          ? 'Próximo ${substitutionWhenLabel(nextAt, now)}'
          : 'O convite vence antes do próximo',
    );
  }

  final SubstitutionTurnCopy copy;
  final SubstitutionTurnTime time;
  final SubstitutionTurnProgress progress;
  final List<SubstitutionTurnRow> rows;
  final SubstitutionTurnAction primary;

  /// O caminho de apoio quando a troca acabou.
  final SubstitutionTurnAction? secondary;

  /// "Próximo hoje às 12:20", enquanto não dá para lembrar de novo.
  final String? nextReminder;

  SubstitutionTurnStage get stage => copy.stage;
  SubstitutionTurnCast get cast => copy.cast;

  /// Só quem convidou lembra e cancela, e só enquanto se espera.
  bool get canAct => stage.isWaiting && cast.canAct;

  /// O lugar aberto leva a chamar outra pessoa.
  bool get isSeatOpen => primary == SubstitutionTurnAction.another;

  bool get isAsking => canAct && progress.isAsking;

  bool get _isReminding =>
      canAct && progress.reminder != SubstitutionReminderStep.idle;
  bool get isSending =>
      _isReminding && progress.reminder == SubstitutionReminderStep.sending;
  bool get isSent =>
      _isReminding && progress.reminder == SubstitutionReminderStep.sent;

  String get primaryLabel {
    if (isSending) return 'Enviando';
    if (isSent) return 'Lembrete enviado';
    if (primary != SubstitutionTurnAction.remind) return primary.label;
    if (progress.error != null) return 'Tentar de novo';
    final name = cast.incoming.firstName;
    return name == null ? primary.label : 'Lembrar $name';
  }

  static DateTime? _latest(DateTime? a, DateTime? b) {
    if (a == null || b == null) return a ?? b;
    return a.isAfter(b) ? a : b;
  }

  static (SubstitutionTurnAction, SubstitutionTurnAction?) _actions(
    SubstitutionTurnCopy copy, {
    required bool canRemind,
  }) {
    final cast = copy.cast;
    final facts = copy.facts;
    final hasRegistration = facts.isMine && facts.registrationId != null;
    switch (copy.stage) {
      case SubstitutionTurnStage.waiting when cast.canAct:
        return (
          canRemind
              ? SubstitutionTurnAction.remind
              : SubstitutionTurnAction.message,
          null,
        );
      case SubstitutionTurnStage.waiting when cast.incoming.isViewer:
        return (SubstitutionTurnAction.invite, null);
      case SubstitutionTurnStage.done:
        // Quem saiu não abre mais a inscrição.
        final isOut = cast.leaving.isViewer || facts.registrationId == null;
        return (
          isOut
              ? SubstitutionTurnAction.tournament
              : SubstitutionTurnAction.registration,
          null,
        );
      default:
        if (!hasRegistration) return (SubstitutionTurnAction.back, null);
        final canCall =
            cast.canAct &&
            copy.stage.isEnded &&
            copy.stage != SubstitutionTurnStage.bracket &&
            !facts.isBracketPublished &&
            !facts.isTournamentCancelled;
        return canCall
            ? (
                SubstitutionTurnAction.another,
                SubstitutionTurnAction.registration,
              )
            : (
                SubstitutionTurnAction.registration,
                SubstitutionTurnAction.tournament,
              );
    }
  }

  static List<SubstitutionTurnRow> _rows(
    SubstitutionTurnCopy copy,
    String viewerUid,
    SubstitutionTurnError? error,
  ) {
    final money = substitutionMoneyText(copy);
    return [
      SubstitutionTurnRow(SubstitutionTurnRowKind.spot, copy.safety),
      if (error != null && copy.stage.isWaiting)
        SubstitutionTurnRow(SubstitutionTurnRowKind.alert, (
          title: error.message,
          note: error.note,
        ))
      else if (money != null)
        SubstitutionTurnRow(
          SubstitutionTurnRowKind.money,
          money,
          canPay: _canPay(copy, viewerUid),
        ),
    ];
  }

  static bool _canPay(SubstitutionTurnCopy copy, String viewerUid) {
    final facts = copy.facts;
    final isDue = switch (facts.money) {
      SubstitutionTurnMoney.partial || SubstitutionTurnMoney.unpaid => true,
      _ => false,
    };
    return isDue &&
        facts.isMine &&
        facts.registrationId != null &&
        !facts.isWaitlist &&
        !facts.isTournamentCancelled &&
        !facts.paidUids.contains(viewerUid) &&
        !copy.isHoldOver;
  }

  static List<SubstitutionTurnRow> _doneRows(
    SubstitutionTurnCopy copy, {
    required bool isFresh,
  }) => [
    SubstitutionTurnRow(
      SubstitutionTurnRowKind.departure,
      copy.departure(isFresh: isFresh),
    ),
    SubstitutionTurnRow(SubstitutionTurnRowKind.organizer, copy.organizer),
    SubstitutionTurnRow(
      SubstitutionTurnRowKind.money,
      substitutionKeptText(copy),
    ),
  ];
}
