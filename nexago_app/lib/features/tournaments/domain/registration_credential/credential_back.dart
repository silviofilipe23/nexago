import 'package:flutter/foundation.dart';

import 'credential_actions.dart';
import 'credential_format.dart';
import 'credential_front.dart';
import 'credential_models.dart';
import 'credential_stage.dart';

/// Dito antes de qualquer pedido de cancelamento.
const String kCredentialRefundNotice =
    'A nexaGO não processa o reembolso. A devolução é combinada direto com o '
    'organizador.';

/// Um recado no verso.
@immutable
class CredentialNote {
  const CredentialNote(this.title, this.text, this.tone, {this.button});

  final String title;
  final String text;
  final CredentialTone tone;
  final CredentialButton? button;
}

/// A parte de uma pessoa, ou de um lugar aberto.
@immutable
class CredentialPart {
  const CredentialPart({
    required this.name,
    required this.status,
    required this.tone,
    this.person,
  });

  /// Nulo no lugar aberto.
  final CredentialPerson? person;
  final String name;
  final String status;
  final CredentialTone tone;
}

/// O que o verso mostra, fora dos formulários.
@immutable
class CredentialBack {
  const CredentialBack({
    required this.title,
    required this.subtitle,
    required this.total,
    required this.balance,
    required this.balanceTone,
    required this.parts,
    required this.notes,
    required this.exits,
    this.uniformButton,
  });

  final String title;
  final String subtitle;
  final String total;
  final String balance;
  final CredentialTone balanceTone;
  final List<CredentialPart> parts;
  final List<CredentialNote> notes;
  final List<CredentialButton> exits;

  /// "Trocar meu uniforme"; nulo quando não dá mais.
  final String? uniformButton;
}

CredentialBack credentialBack(
  RegistrationCredential c,
  CredentialStage stage,
  CredentialUniformState? uniform,
) {
  final isAllPaid = c.isPaid;
  final (balance, balanceTone) = switch (stage) {
    CredentialStage.waitlist when c.isFree => (
      'Na espera',
      CredentialTone.neutral,
    ),
    _ when isAllPaid && c.isFree => ('Confirmada', CredentialTone.good),
    _ when isAllPaid => ('Tudo pago', CredentialTone.good),
    _ when c.isFree && stage.isClosed => ('', CredentialTone.neutral),
    _ when c.isFree => ('Falta confirmar', CredentialTone.warning),
    CredentialStage.waitlist when !c.hasAnyPayment => (
      'Nada foi pago',
      CredentialTone.neutral,
    ),
    _ when c.hasAnyPayment => (
      '${credentialMoney(c.paidAmount)} pagos',
      CredentialTone.warning,
    ),
    _ when stage.isClosed => ('Nada foi pago', CredentialTone.neutral),
    _ => ('Nada pago ainda', CredentialTone.warning),
  };
  return CredentialBack(
    title: c.kind == CredentialKind.individual
        ? 'Sua inscrição'
        : credentialNames(c),
    subtitle: _subtitle(c, stage, uniform),
    total: c.entryFee <= 0 ? 'Grátis' : credentialMoney(c.entryFee),
    balance: balance,
    balanceTone: balanceTone,
    parts: c.kind == CredentialKind.individual || c.entryFee <= 0
        ? const []
        : _parts(c, stage),
    notes: _notes(c, stage),
    exits: _exits(c, stage),
    uniformButton: uniform == null || !uniform.isOpen
        ? null
        : uniform.isChosen
        ? 'Trocar meu uniforme'
        : 'Escolher meu uniforme',
  );
}

String _subtitle(
  RegistrationCredential c,
  CredentialStage stage,
  CredentialUniformState? uniform,
) {
  if (uniform == null) return c.categoryName;
  if (stage == CredentialStage.over) return 'Uniforme do torneio';
  final deadline = uniform.deadline;
  if (!uniform.isOpen) return 'O prazo do uniforme acabou';
  if (!uniform.isChosen) {
    return deadline == null
        ? 'Escolha o seu uniforme'
        : 'Escolha o uniforme até ${credentialWeekday(deadline)}';
  }
  return deadline == null
      ? c.categoryName
      : 'Troque o uniforme até ${credentialWeekday(deadline)}';
}

List<CredentialPart> _parts(RegistrationCredential c, CredentialStage stage) {
  final isTeam = c.kind == CredentialKind.team;
  final owes = !stage.isClosed && stage != CredentialStage.waitlist;
  final share = credentialMoney(c.share);
  // Quem pagou por todos: a parte dos outros não foi uma cobrança.
  final paidAlone = c.isPaid && c.isPartnerPending;
  return [
    for (final person in c.ordered)
      CredentialPart(
        person: person,
        name: person.isMe ? 'Você' : person.label,
        status: person.hasPaid || c.isPaid
            ? paidAlone && !isTeam
                  ? '${credentialMoney(c.entryFee)} pago'
                  : isTeam
                  ? share
                  : '$share pago'
            : owes
            ? 'Falta $share'
            : share,
        tone: person.hasPaid || c.isPaid
            ? CredentialTone.good
            : owes
            ? CredentialTone.warning
            : CredentialTone.neutral,
      ),
    if (c.isPartnerPending && !stage.isClosed)
      for (var i = 0; i < c.openSeats; i++)
        CredentialPart(
          name: 'Lugar aberto',
          status: c.isPaid ? 'Não paga' : 'Falta $share',
          tone: c.isPaid ? CredentialTone.good : CredentialTone.warning,
        ),
  ];
}

List<CredentialNote> _notes(RegistrationCredential c, CredentialStage stage) {
  final main = _mainNote(c, stage);
  final past = _pastSwaps(c.history);
  return [?main, if (stage != CredentialStage.left) ?past];
}

CredentialNote? _mainNote(RegistrationCredential c, CredentialStage stage) {
  if (stage == CredentialStage.tournamentCancelled) {
    return CredentialNote(
      'O organizador cancelou o torneio',
      c.hasMoney
          ? kCredentialRefundNotice
          : c.isFree
          ? 'A inscrição era grátis.'
          : 'Nada foi pago.',
      CredentialTone.warning,
    );
  }
  if (stage.isClosed) return null;
  final request = c.request;
  if (request != null) {
    if (request.isPending) {
      return const CredentialNote(
        'Cancelamento pedido',
        'Falta a resposta do organizador. A inscrição continua valendo.',
        CredentialTone.warning,
      );
    }
    final answer = request.answer.trim();
    return CredentialNote(
      'Cancelamento recusado',
      answer.isEmpty
          ? 'O organizador não deixou resposta. A inscrição continua valendo.'
          : 'Organizador: “$answer”',
      CredentialTone.danger,
    );
  }
  final swap = c.swap;
  if (swap != null) {
    final out = swap.outName.trim().split(RegExp(r'\s+')).first;
    return CredentialNote(
      out.isEmpty ? 'Troca por ${swap.inName}' : '$out por ${swap.inName}',
      'Convite sem resposta.',
      CredentialTone.warning,
      button: const CredentialButton(
        CredentialAction.followSwap,
        'Ver troca',
        CredentialGlyph.swap,
      ),
    );
  }
  if (stage == CredentialStage.othersShare) {
    final missing = c.unpaidOthers;
    final name = missing.length == 1 ? missing.single.firstName : '';
    final verb = c.isFree ? 'confirmar' : 'pagar';
    return CredentialNote(
      name.isNotEmpty
          ? 'A inscrição confirma quando $name $verb'
          : c.isFree
          ? 'A inscrição confirma com todos'
          : 'A inscrição confirma com tudo pago',
      c.canExpire
          ? 'Até lá, a vaga ainda pode vencer.'
          : 'A vaga não vence mais.',
      CredentialTone.warning,
    );
  }
  if (stage == CredentialStage.openSeat &&
      c.isPaid &&
      c.entryFee > 0 &&
      c.kind == CredentialKind.duo) {
    return const CredentialNote(
      'Você pagou a dupla inteira',
      'Quem entrar não paga.',
      CredentialTone.warning,
    );
  }
  if (c.awaitsOrganizerCheck) {
    return CredentialNote(
      'Pagamento informado',
      stage == CredentialStage.waitlist
          ? 'O organizador ainda vai conferir.'
          : 'O organizador ainda vai conferir. A vaga já é sua.',
      CredentialTone.neutral,
    );
  }
  return null;
}

CredentialNote? _pastSwaps(List<CredentialPastSwap> history) {
  if (history.isEmpty) return null;
  String line(CredentialPastSwap s) =>
      '${s.inName} entrou no lugar de ${s.outName}';
  final last = history.last;
  final at = last.at;
  return CredentialNote(
    line(last),
    [
      if (at != null) 'Troca feita em ${credentialDay(at)}',
      for (final older in history.reversed.skip(1)) 'Antes, ${line(older)}',
    ].join('\n'),
    CredentialTone.neutral,
  );
}

List<CredentialButton> _exits(RegistrationCredential c, CredentialStage stage) {
  final isOpen = !stage.isClosed;
  final group = c.kind == CredentialKind.team ? 'equipe' : 'dupla';
  return [
    if (isOpen && c.canSwap && c.swap == null)
      CredentialButton(
        CredentialAction.swapAthlete,
        'Trocar atleta',
        CredentialGlyph.swap,
        spoken: 'Trocar atleta da $group',
      ),
    if (isOpen && c.canLeaveTeam)
      const CredentialButton(
        CredentialAction.leaveTeam,
        'Sair da equipe',
        CredentialGlyph.leave,
      )
    else if (isOpen && c.canCancel && !(c.request?.isPending ?? false))
      CredentialButton(
        CredentialAction.cancel,
        stage == CredentialStage.waitlist && !c.hasAnyPayment
            ? 'Sair da lista'
            : 'Cancelar',
        CredentialGlyph.leave,
        spoken: 'Cancelar a inscrição',
      ),
    // Quem já não tem inscrição não recebe o contato.
    if (stage != CredentialStage.left)
      const CredentialButton(
        CredentialAction.contactOrganizer,
        'Organizador',
        CredentialGlyph.chat,
        spoken: 'Falar com o organizador',
      ),
  ];
}

/// Os textos de quem quer sair da inscrição.
@immutable
class CredentialCancelCopy {
  const CredentialCancelCopy({
    required this.isRequest,
    required this.title,
    required this.message,
    required this.button,
    this.hasRefund = false,
  });

  /// Com pagamento, quem decide é o organizador.
  final bool isRequest;

  /// Há dinheiro para combinar a devolução.
  final bool hasRefund;
  final String title;
  final String message;
  final String button;
}

CredentialCancelCopy credentialCancelCopy(
  RegistrationCredential c,
  CredentialStage stage,
) {
  final whose = switch (c.kind) {
    CredentialKind.individual => 'A sua inscrição',
    CredentialKind.duo => 'A inscrição da dupla',
    CredentialKind.team => 'A inscrição da equipe',
  };
  if (c.hasAnyPayment) {
    return CredentialCancelCopy(
      isRequest: true,
      hasRefund: c.hasMoney,
      title: 'Pedir cancelamento',
      message:
          'Quem decide é o organizador. Até a resposta, '
          '${whose[0].toLowerCase()}${whose.substring(1)} continua valendo.',
      button: 'Enviar pedido',
    );
  }
  if (stage == CredentialStage.waitlist) {
    return CredentialCancelCopy(
      isRequest: false,
      title: 'Sair da lista de espera',
      message: switch (c.kind) {
        CredentialKind.individual =>
          'Você sai da lista de espera do ${c.tournamentName}.',
        CredentialKind.duo =>
          'Vocês saem da lista de espera do ${c.tournamentName}.',
        CredentialKind.team =>
          'A equipe sai da lista de espera do ${c.tournamentName}.',
      },
      button: 'Sair da lista',
    );
  }
  return CredentialCancelCopy(
    isRequest: false,
    title: 'Cancelar a inscrição',
    message: switch (c.kind) {
      CredentialKind.individual =>
        'Nada foi pago. A sua vaga é liberada na hora.',
      CredentialKind.duo =>
        'Nada foi pago. A vaga da dupla é liberada na hora.',
      CredentialKind.team =>
        'Nada foi pago. A vaga da equipe é liberada na hora.',
    },
    button: 'Cancelar inscrição',
  );
}
