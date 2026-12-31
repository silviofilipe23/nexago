import '../substitution_journey_logic.dart';
import '../tournament_partner_invite.dart';
import 'substitution_turn_facts.dart';
import 'substitution_turn_people.dart';
import 'substitution_turn_time.dart';

/// Os momentos da tela. Só o convite passa de um para o outro.
enum SubstitutionTurnStage {
  waiting,

  /// Aceito: a troca vale.
  done,
  declined,
  expired,
  cancelled,

  /// A chave saiu antes da resposta.
  bracket,

  /// Deixou de valer por outro motivo, ou por um que o app não conhece.
  closed;

  factory SubstitutionTurnStage.of(
    TournamentPartnerInvite invite,
    DateTime now,
  ) => switch (substitutionOutcomeOf(invite.status, invite.expiresAt, now)) {
    SubstitutionInviteOutcome.pending => waiting,
    SubstitutionInviteOutcome.accepted => done,
    SubstitutionInviteOutcome.declined => declined,
    SubstitutionInviteOutcome.expired => expired,
    SubstitutionInviteOutcome.cancelled => cancelled,
    SubstitutionInviteOutcome.stale =>
      invite.staleReason == _bracketPublished ? bracket : closed,
  };

  static const String _bracketPublished = 'bracket_published';

  bool get isWaiting => this == waiting;
  bool get isDone => this == done;

  /// Acabou sem troca.
  bool get isEnded => !isWaiting && !isDone;
}

/// Título e apoio.
typedef SubstitutionTurnText = ({String title, String note});

/// As frases da tela. Nome desconhecido vira texto neutro, nunca um nome
/// inventado.
class SubstitutionTurnCopy {
  const SubstitutionTurnCopy({
    required this.stage,
    required this.cast,
    required this.facts,
    required this.invite,
    required this.now,
  });

  final SubstitutionTurnStage stage;
  final SubstitutionTurnCast cast;
  final SubstitutionTurnFacts facts;
  final TournamentPartnerInvite invite;
  final DateTime now;

  static const String remindFailed = 'Não foi possível enviar o lembrete.';
  static const String cancelFailed =
      'Não foi possível cancelar. Tente de novo.';
  static const String stillValid = 'O convite continua valendo.';
  static const String nothingChanged = 'Nada mudou na troca.';
  static const String inviteFailed = 'O convite não saiu.';
  static const String tryAgain = 'Confira a internet e tente de novo.';
  static const String cancelTitle = 'Cancelar a troca?';

  String get _unit => cast.unit;
  String? get _in => cast.incoming.firstName;
  String? get _out => cast.leaving.firstName;
  bool get _isInViewer => cast.incoming.isViewer;
  bool get _isOutViewer => cast.leaving.isViewer;

  /// Quem entra e quem sai, no meio da frase.
  String get _inWord => _isInViewer ? 'você' : _in ?? 'quem você chamou';
  String get _outWord => _isOutViewer ? 'você' : _out ?? 'quem sai';
  String get _team => cast.teamName ?? 'A equipe';

  // ── cabeçalho ────────────────────────────────────────────────────────────

  String get header => facts.tournamentName ?? 'Substituição';

  String get headerNote {
    if (stage.isWaiting) return 'Substituição em curso';
    if (stage == SubstitutionTurnStage.cancelled) {
      return 'Substituição cancelada';
    }
    if (stage.isEnded) return 'Substituição encerrada';
    final when = [?facts.dateLabel, ?facts.place].join(' · ');
    return when.isEmpty ? 'Substituição concluída' : when;
  }

  // ── palco ────────────────────────────────────────────────────────────────

  /// O nome na fita e o que vem depois dele, que nunca é cortado.
  ({String name, String tail}) get band {
    final name = cast.isTeam ? cast.teamName ?? 'Equipe' : 'Dupla';
    final hasName = cast.isTeam && cast.teamName != null;
    return (
      name: name.toUpperCase(),
      tail: switch (stage) {
        SubstitutionTurnStage.done when !hasName => 'NOVA',
        // Sem saber o motivo, a dupla de agora pode já ser outra.
        SubstitutionTurnStage.closed => 'NO PEDIDO',
        _ => 'AGORA',
      },
    );
  }

  String get stayingPlate {
    if (cast.isTeam) {
      final count = cast.staying.length;
      return switch (count) {
        0 => 'Equipe',
        1 => 'Fica 1',
        _ => 'Ficam $count',
      };
    }
    final name = cast.partner.firstName;
    if (!stage.isWaiting) return name ?? 'Dupla';
    return name == null ? 'Fica' : '$name fica';
  }

  String get leavingPlate {
    final name = _isOutViewer ? 'Você' : _out;
    if (!stage.isWaiting) return name ?? 'Saída';
    return name == null ? 'Sai' : '$name sai';
  }

  String get incomingPlate {
    final name = _isInViewer ? 'Você' : _in;
    if (!stage.isWaiting) return name ?? 'Entrada';
    return name == null ? 'Entra' : '$name entra';
  }

  /// Acima disso o nome fica numa linha só dele.
  static const int _shortName = 7;

  /// O que se sabe da resposta.
  SubstitutionTurnText get status => switch (stage) {
    SubstitutionTurnStage.waiting => _waiting,
    SubstitutionTurnStage.done => (
      title: 'A troca está valendo',
      note: _joined,
    ),
    SubstitutionTurnStage.declined => (
      title: _isInViewer
          ? 'Você não\nvai entrar'
          : _in == null
          ? 'O convite foi\nrecusado'
          : '$_in não\nvai entrar',
      note: _goesOn,
    ),
    SubstitutionTurnStage.expired => (
      title: 'O convite\nvenceu',
      note: _lapsed,
    ),
    SubstitutionTurnStage.cancelled => (
      title: 'Troca\ncancelada',
      note: _in == null || _isInViewer
          ? 'O convite\nnão vale mais'
          : 'O convite de $_in\nnão vale mais',
    ),
    SubstitutionTurnStage.bracket => (
      title: 'A chave foi\npublicada',
      note: 'Não dá mais para\ntrocar pelo app',
    ),
    SubstitutionTurnStage.closed => (
      title: 'O convite não\nvale mais',
      note: 'Esta troca\nnão foi feita',
    ),
  };

  SubstitutionTurnText get _waiting {
    final viewedAt = invite.viewedAt;
    final sent = invite.hasCreatedAt
        ? 'Enviado ${substitutionWhenLabel(invite.createdAt, now)}'
        : 'sem resposta ainda';
    if (_isInViewer) return (title: 'Você ainda\nnão respondeu', note: sent);
    final name = _in;
    if (viewedAt == null) {
      return (
        title: name == null
            ? 'Convite ainda\nnão visto'
            : '$name ainda\nnão viu',
        note: sent,
      );
    }
    return (
      title: name == null
          ? 'O convite\nfoi visto'
          : name.length > _shortName
          ? '$name\nviu'
          : '$name viu',
      note:
          '${substitutionWhenLabel(viewedAt, now)}\n'
          'sem resposta ainda',
    );
  }

  String get _goesOn {
    if (cast.isTeam) return '$_team segue\ncomo está';
    final partner = cast.partner.firstName;
    if (partner == null) return 'A dupla segue\ncomo está';
    if (_isOutViewer) return 'A dupla segue\nvocê e $partner';
    return _out == null
        ? 'A dupla segue\ncomo está'
        : 'A dupla segue\n$partner e $_out';
  }

  String get _lapsed {
    if (_isInViewer) return 'Você não respondeu';
    final hasSeen = invite.viewedAt != null;
    final name = _in;
    if (name == null) return hasSeen ? 'Sem resposta' : 'Ninguém abriu';
    return hasSeen ? '$name não\nrespondeu' : '$name não abriu\no convite';
  }

  /// "Bia e Mari · Feminino Intermediário".
  String get _joined => [_together, ?facts.categoryName].join(' · ');

  String get _together {
    if (cast.isTeam) return cast.teamName ?? 'Equipe com $_inWord';
    final partner = cast.partner.firstName;
    return partner == null ? 'Dupla com $_inWord' : '$partner e $_inWord';
  }

  /// Quem jogaria, durante a prévia.
  String get previewTitle {
    if (cast.isTeam) return '$_team com $_inWord';
    final partner = cast.partner.firstName;
    return partner == null ? 'A dupla com $_inWord' : '$partner e $_inWord';
  }

  // ── garantias ────────────────────────────────────────────────────────────

  /// A vaga não depende de um pagamento com hora para acabar.
  bool get _isSpotSafe =>
      !facts.isWaitlist &&
      !facts.isTournamentCancelled &&
      (facts.isPaid == true ||
          (facts.isHoldKnown && facts.holdExpiresAt == null));

  DateTime? get _hold => facts.isPaid == true ? null : facts.holdExpiresAt;
  bool get isHoldOver => _hold != null && !now.isBefore(_hold!);

  SubstitutionTurnText get safety {
    if (stage.isWaiting) {
      final notes = [
        if (_isSpotSafe) 'A vaga é de vocês.',
        if (!_isOutViewer) 'O app só avisa $_outWord depois.',
      ];
      return (
        title: '${_capital(_outWord)} segue na $_unit até $_inWord aceitar',
        note: notes.isEmpty ? 'Nada muda antes disso.' : notes.join(' '),
      );
    }
    if (stage == SubstitutionTurnStage.closed && cast.canAct && !facts.isMine) {
      return (
        title: 'Não encontramos a sua inscrição',
        note: 'Ela pode ter sido cancelada.',
      );
    }
    if (stage == SubstitutionTurnStage.closed) {
      return (
        title: 'Esta troca não mudou a inscrição',
        note: 'Veja nela quem está na $_unit agora.',
      );
    }
    return (
      title: _spotTitle,
      note: stage == SubstitutionTurnStage.bracket
          ? 'Para trocar agora, fale com a organização.'
          : _isOutViewer
          ? 'Você segue na $_unit.'
          : '${_capital(_outWord)} segue na $_unit e não recebeu aviso.',
    );
  }

  String get _spotTitle {
    if (_isSpotSafe) return 'A vaga continua de vocês';
    final hold = _hold;
    if (hold == null || facts.isWaitlist || facts.isTournamentCancelled) {
      return 'A inscrição continua como estava';
    }
    return isHoldOver
        ? 'O prazo para pagar acabou'
        : 'Vaga guardada até ${substitutionWhenLabel(hold, now)}';
  }

  String get cancelNote {
    final whose = _in == null ? 'O convite' : 'O convite de $_in';
    final after = _isOutViewer
        ? 'você segue na $_unit'
        : _out == null
        ? 'a $_unit segue como está'
        : 'a $_unit segue com $_out';
    return '$whose deixa de valer e $after.';
  }

  // ── depois do aceite ─────────────────────────────────────────────────────

  /// O que mudou para quem saiu. [isFresh]: a tela viu o aceite chegar.
  SubstitutionTurnText departure({required bool isFresh}) {
    if (_isOutViewer) {
      final partner = cast.partner.firstName;
      return (
        title: 'Você saiu da $_unit',
        note: cast.isTeam || partner == null
            ? '${cast.isTeam ? _team : 'A dupla'} segue com $_inWord.'
            : '$partner joga com $_inWord.',
      );
    }
    if (_isInViewer) {
      return (
        title: 'Você entrou na $_unit',
        note: _out == null
            ? 'A $_unit já está atualizada.'
            : 'No lugar de $_out.',
      );
    }
    return (
      title: 'O app avisou ${_out ?? 'quem saiu'}${isFresh ? ' agora' : ''}',
      note: _out == null || _in == null
          ? 'A $_unit já está atualizada.'
          : '$_out já sabe que $_in entrou.',
    );
  }

  SubstitutionTurnText get organizer {
    final reason = substitutionReasonLabels[invite.reason];
    return (
      title: 'A organização também sabe',
      note: reason == null ? 'Sem motivo informado' : 'Motivo enviado: $reason',
    );
  }

  static String _capital(String text) =>
      text[0].toUpperCase() + text.substring(1);
}
