import 'package:flutter/foundation.dart';

import '../registration_wallet/wallet_deadline.dart' show walletClock;
import 'credential_format.dart';
import 'credential_models.dart';
import 'credential_stage.dart';

/// A cor que diz o estado: cordão, luz e contorno.
enum CredentialTone { good, warning, danger, neutral }

/// Que ícone acompanha um texto; o desenho é do widget.
enum CredentialGlyph {
  check,
  clock,
  close,
  plus,
  route,
  calendar,
  share,
  bracket,
  chat,
  shirt,
  swap,
  leave,
  flip,
  trophy,
  wallet,
  pencil,
  minus,
  back,
}

/// Quanto o destaque ocupa.
enum CredentialHeroSize { giant, clock, money, phrase, range }

/// O destaque da frente: um número ou uma frase curta.
@immutable
class CredentialHero {
  const CredentialHero({
    required this.size,
    required this.big,
    this.over = '',
    this.prefix = '',
    this.suffix = '',
    this.line = '',
    this.support = '',
    this.isWarning = false,
    this.spoken,
  });

  final CredentialHeroSize size;

  /// Acima do destaque.
  final String over;
  final String prefix;
  final String big;
  final String suffix;
  final String line;
  final String support;
  final bool isWarning;

  /// Para o leitor de tela, quando ler as partes em ordem não basta.
  final String? spoken;

  String get semantics =>
      spoken ??
      [
        [over, '$prefix$big', suffix].where((t) => t.isNotEmpty).join(' '),
        line,
        support,
      ].where((t) => t.isNotEmpty).join('. ').replaceAll('\n', ' ');
}

/// O selo acima do destaque.
@immutable
class CredentialBadge {
  const CredentialBadge(this.text, this.glyph, this.tone);

  final String text;
  final CredentialGlyph glyph;
  final CredentialTone tone;
}

/// A faixa de baixo, que chama para o verso.
@immutable
class CredentialStrip {
  const CredentialStrip(
    this.title,
    this.detail,
    this.glyph, {
    this.tone = CredentialTone.neutral,
  });

  final String title;
  final String detail;
  final CredentialGlyph glyph;
  final CredentialTone tone;
}

CredentialTone credentialTone(CredentialStage stage) => switch (stage) {
  CredentialStage.tournamentCancelled => CredentialTone.danger,
  CredentialStage.left || CredentialStage.over => CredentialTone.neutral,
  _ when stage.isConfirmed => CredentialTone.good,
  _ => CredentialTone.warning,
};

/// A palavra no cordão. Curta: ela tem o espaço de um cadarço.
String credentialLanyard(RegistrationCredential c, CredentialStage stage) =>
    switch (stage) {
      CredentialStage.left => 'CANCELADA',
      CredentialStage.tournamentCancelled => 'CANCELADO',
      CredentialStage.waitlist => 'NA ESPERA',
      CredentialStage.over => 'ENCERRADO',
      _ when stage.isConfirmed => 'CONFIRMADA',
      _ => 'FALTA ALGO',
    };

CredentialBadge credentialBadge(
  RegistrationCredential c,
  CredentialStage stage,
) {
  CredentialBadge waiting(String text) =>
      CredentialBadge(text, CredentialGlyph.clock, CredentialTone.warning);
  return switch (stage) {
    CredentialStage.left => const CredentialBadge(
      'Você saiu',
      CredentialGlyph.close,
      CredentialTone.neutral,
    ),
    CredentialStage.tournamentCancelled => const CredentialBadge(
      'Cancelado',
      CredentialGlyph.close,
      CredentialTone.danger,
    ),
    CredentialStage.over => const CredentialBadge(
      'Encerrado',
      CredentialGlyph.check,
      CredentialTone.neutral,
    ),
    CredentialStage.waitlist => waiting('Sem vaga garantida'),
    CredentialStage.openSeat => waiting(
      c.kind == CredentialKind.team ? 'Falta gente' : 'Falta a dupla',
    ),
    CredentialStage.unpaid || CredentialStage.myShare => waiting(
      c.isFree ? 'Falta confirmar' : 'Falta pagar',
    ),
    CredentialStage.othersShare => waiting('Ainda não confirmada'),
    CredentialStage.today ||
    CredentialStage.bracket ||
    CredentialStage.confirmed => const CredentialBadge(
      'Confirmada',
      CredentialGlyph.check,
      CredentialTone.good,
    ),
  };
}

CredentialHero credentialHero(
  RegistrationCredential c,
  CredentialStage stage,
  DateTime now,
) {
  final when = _when(c);
  final where = _where(c);
  switch (stage) {
    case CredentialStage.left:
      return const CredentialHero(
        size: CredentialHeroSize.phrase,
        big: 'Inscrição\ncancelada',
        line: 'Nenhum pagamento foi feito',
        support: 'A vaga foi liberada.',
      );
    case CredentialStage.tournamentCancelled:
      return CredentialHero(
        size: CredentialHeroSize.phrase,
        big: 'O torneio\nfoi\ncancelado',
        line: c.hasMoney
            ? '${credentialMoney(c.paidAmount)} pagos'
            : c.isFree
            ? 'Inscrição grátis'
            : 'Nada foi pago',
        support: c.hasMoney
            ? 'A devolução é combinada direto com o organizador.'
            : '',
      );
    case CredentialStage.over:
      final start = c.start;
      if (start == null) {
        return CredentialHero(
          size: CredentialHeroSize.phrase,
          big: 'O torneio\njá foi',
          line: c.venue,
          support: c.city,
        );
      }
      final (days, month) = credentialRange(start, c.end);
      return CredentialHero(
        size: CredentialHeroSize.range,
        over: 'Foi em',
        big: days,
        suffix: month,
        line: c.venue,
        support: c.city,
      );
    case CredentialStage.waitlist:
      return CredentialHero(
        size: CredentialHeroSize.phrase,
        big: 'Lista de\nespera',
        line: c.hasMoney ? '${credentialMoney(c.paidAmount)} pagos' : when,
        support: switch (c.kind) {
          CredentialKind.individual => 'Você entra se abrir uma vaga.',
          CredentialKind.duo => 'Vocês entram se abrir uma vaga.',
          CredentialKind.team => 'A equipe entra se abrir uma vaga.',
        },
      );
    case CredentialStage.openSeat:
      return _openSeat(c, now);
    case CredentialStage.unpaid:
      return _unpaid(c, now);
    case CredentialStage.myShare:
      return _hold(
            c,
            now,
            over: c.isFree ? 'Para confirmar' : 'Para pagar a sua parte',
            line: c.isFree ? 'Inscrição grátis' : credentialMoney(c.share),
          ) ??
          (c.isFree
              ? _freeUnconfirmed(when)
              : _money(
                  c.share,
                  over: 'Falta a sua parte',
                  line: when,
                  support: where,
                ));
    case CredentialStage.othersShare:
      return _othersShare(c, now);
    case CredentialStage.today:
      return _today(c, now, where);
    case CredentialStage.bracket:
      final match = c.match;
      final at = match?.at;
      if (match != null && at != null) {
        final days = credentialDaysBetween(now, at);
        return CredentialHero(
          size: CredentialHeroSize.clock,
          over: '${_matchName(match)} ${_inDays(days)}',
          big: credentialTime(at),
          line: _join([credentialWeekday(at), match.court]),
          support: _join([c.venue, match.phase]),
        );
      }
      return _countdown(c, now, when, where);
    case CredentialStage.confirmed:
      return _countdown(c, now, when, where);
  }
}

CredentialHero _countdown(
  RegistrationCredential c,
  DateTime now,
  String when,
  String where,
) {
  final start = c.start;
  if (start == null) {
    return CredentialHero(
      size: CredentialHeroSize.phrase,
      big: 'Vaga\ngarantida',
      line: 'Data a confirmar',
      support: where,
    );
  }
  final days = credentialDaysBetween(now, start);
  return CredentialHero(
    size: CredentialHeroSize.giant,
    over: days == 1 ? 'Falta' : 'Faltam',
    big: '$days',
    suffix: days == 1 ? 'dia' : 'dias',
    line: when,
    support: where,
  );
}

CredentialHero _today(RegistrationCredential c, DateTime now, String where) {
  final match = c.match;
  if (match == null) {
    return CredentialHero(
      size: CredentialHeroSize.phrase,
      big: 'É dia de\ntorneio',
      line: where,
      support: c.isBracketPublished ? '' : 'A chave ainda não saiu.',
    );
  }
  final court = match.court ?? '';
  final place = _join([c.venue, match.phase]);
  if (match.isLive || match.isCalled) {
    return CredentialHero(
      size: CredentialHeroSize.phrase,
      big: match.isLive ? 'Jogo em\nandamento' : 'Chamaram\no seu jogo',
      line: court,
      support: place,
    );
  }
  final at = match.at;
  if (at == null) {
    return CredentialHero(
      size: CredentialHeroSize.phrase,
      big: 'É dia de\ntorneio',
      line: court.isEmpty ? 'Jogo ainda sem horário' : '$court, sem horário',
      support: place,
    );
  }
  final days = credentialDaysBetween(now, at);
  final minutes = at.difference(now).inMinutes;
  if (days == 0 && minutes > 0 && minutes < 100) {
    return CredentialHero(
      size: CredentialHeroSize.giant,
      over: '${_matchName(match)} hoje, em',
      big: '$minutes',
      suffix: 'min',
      line: _join([credentialTime(at), match.court]),
      support: place,
    );
  }
  return CredentialHero(
    size: CredentialHeroSize.clock,
    over: days == 0
        ? '${_matchName(match)} hoje, às'
        : days > 0
        ? '${_matchName(match)} ${_inDays(days)}'
        : _matchName(match),
    big: credentialTime(at),
    line: days == 0 && court.isNotEmpty
        ? court
        : _join([credentialWeekday(at), match.court]),
    support: place,
  );
}

CredentialHero _othersShare(RegistrationCredential c, DateTime now) {
  final missing = c.unpaidOthers;
  final name = missing.length == 1 ? missing.single.firstName : '';
  final verb = c.isFree ? 'confirmar' : 'pagar';
  final who = name.isNotEmpty
      ? 'Falta $name $verb'
      : missing.length > 1
      ? 'Faltam ${missing.length} $verb'
      : c.isFree
      ? 'Falta confirmar'
      : 'Falta uma parte';
  final line = c.isFree ? 'Você já confirmou' : 'Sua parte já está paga';
  final hold = _hold(c, now, over: who, line: line);
  if (hold != null) return hold;
  final support = [
    if (name.isNotEmpty)
      'A inscrição confirma quando $name $verb.'
    else
      'A inscrição confirma com ${c.isFree ? 'todos' : 'tudo pago'}.',
    if (!c.canExpire) 'A vaga não vence mais.',
  ].join(' ');
  if (c.isFree) {
    return CredentialHero(
      size: CredentialHeroSize.phrase,
      big: name.isEmpty ? 'Falta\nconfirmar' : 'Falta\n$name\nconfirmar',
      line: line,
      support: support,
    );
  }
  return _money(
    c.share * (missing.isEmpty ? 1 : missing.length),
    over: who,
    line: line,
    support: support,
  );
}

CredentialHero _openSeat(RegistrationCredential c, DateTime now) {
  final seats = c.openSeats == 0 ? 1 : c.openSeats;
  final invite = c.invite;
  final hasPaid = c.me?.hasPaid ?? false;
  final line = c.isFree
      ? 'Inscrição grátis'
      : c.isPaid
      ? '${credentialMoney(c.entryFee)} pagos'
            '${c.kind == CredentialKind.duo ? ' por você' : ''}'
      : hasPaid
      ? 'Sua parte já está paga'
      : c.hasAnyPayment
      ? '${credentialMoney(c.paidAmount)} pagos'
      : 'Nada pago ainda';
  return _hold(
        c,
        now,
        over: c.kind == CredentialKind.team
            ? 'Para completar a equipe'
            : 'Para completar a dupla',
        line: line,
      ) ??
      CredentialHero(
        size: CredentialHeroSize.phrase,
        big: c.kind != CredentialKind.team
            ? 'Falta\nalguém\ncom você'
            : seats == 1
            ? 'Falta\n1 atleta\nna equipe'
            : 'Faltam\n$seats atletas\nna equipe',
        line: line,
        support: invite != null
            ? 'Convite enviado a ${invite.name}. Falta a resposta.'
            : c.isPaid || c.isFree
            ? 'Quem entrar não paga.'
            : 'Quem entrar paga ${credentialMoney(c.share)}.',
      );
}

CredentialHero _unpaid(RegistrationCredential c, DateTime now) {
  final when = _when(c);
  final hold = _hold(
    c,
    now,
    over: c.isFree ? 'Para confirmar' : 'Para pagar',
    line: c.isFree
        ? 'Inscrição grátis'
        : c.kind == CredentialKind.individual
        ? credentialMoney(c.entryFee)
        : '${credentialMoney(c.share)} de cada',
  );
  if (hold != null) return hold;
  if (c.isFree) return _freeUnconfirmed(when);
  return _money(
    c.share,
    over: c.kind == CredentialKind.individual ? 'Falta pagar' : 'A sua parte',
    line: when,
    support: _where(c),
  );
}

CredentialHero _freeUnconfirmed(String when) => CredentialHero(
  size: CredentialHeroSize.phrase,
  big: 'Falta\nconfirmar',
  line: 'Inscrição grátis',
  support: when,
);

/// O relógio da vaga; nulo quando não há prazo correndo.
CredentialHero? _hold(
  RegistrationCredential c,
  DateTime now, {
  required String over,
  required String line,
}) {
  final hold = c.holdExpiresAt;
  if (hold == null) return null;
  final left = hold.difference(now);
  if (left <= Duration.zero) {
    return CredentialHero(
      size: CredentialHeroSize.clock,
      over: 'O prazo acabou',
      big: '00:00',
      line: line,
      support: 'A vaga pode ser liberada a qualquer momento.',
      isWarning: true,
    );
  }
  final minutes = (left.inSeconds / 60).ceil();
  return CredentialHero(
    size: CredentialHeroSize.clock,
    over: over,
    big: walletClock(left),
    line: line,
    support: 'Depois desse prazo, a vaga vence.',
    isWarning: true,
    // De minuto em minuto: o leitor de tela não acompanha os segundos.
    spoken:
        '$over, ${minutes <= 1 ? 'menos de 1 minuto' : _spokenLeft(left, minutes)}. '
        '$line. Depois desse prazo, a vaga vence.',
  );
}

String _spokenLeft(Duration left, int minutes) =>
    minutes < 120 ? '$minutes minutos' : '${left.inHours} horas';

CredentialHero _money(
  double reais, {
  required String over,
  required String line,
  required String support,
}) {
  final (symbol, whole, cents) = credentialMoneyParts(reais);
  return CredentialHero(
    size: CredentialHeroSize.money,
    over: over,
    prefix: symbol,
    big: whole,
    suffix: cents,
    line: line,
    support: support,
    isWarning: true,
    spoken: [
      '$over, ${credentialMoney(reais)}',
      line,
      support,
    ].where((t) => t.isNotEmpty).join('. '),
  );
}

CredentialStrip credentialStrip(
  RegistrationCredential c,
  CredentialStage stage,
  CredentialUniformState? uniform,
) {
  final request = c.request;
  if (!stage.isClosed && request != null) {
    return request.isPending
        ? const CredentialStrip(
            'Cancelamento pedido',
            'Ainda sem resposta',
            CredentialGlyph.clock,
            tone: CredentialTone.warning,
          )
        : const CredentialStrip(
            'Cancelamento recusado',
            'Veja a resposta no verso',
            CredentialGlyph.close,
            tone: CredentialTone.danger,
          );
  }
  final swap = c.swap;
  if (!stage.isClosed && swap != null) {
    return CredentialStrip(
      'Falta ${_first(swap.inName)} aceitar a troca',
      c.kind == CredentialKind.team
          ? 'Até lá, a equipe segue igual'
          : 'Até lá, seguem ${credentialNames(c)}',
      CredentialGlyph.swap,
      tone: CredentialTone.warning,
    );
  }
  if (uniform != null && !uniform.isChosen && uniform.isOpen) {
    final deadline = uniform.deadline;
    return CredentialStrip(
      'Falta o seu uniforme',
      deadline == null
          ? 'Escolha no verso'
          : 'Escolha até ${credentialWeekday(deadline)}',
      CredentialGlyph.shirt,
      tone: CredentialTone.warning,
    );
  }
  final money = switch (c) {
    _ when c.isFree => 'Inscrição grátis',
    _ when !c.hasAnyPayment => 'Nada foi pago',
    _ when c.isPaid => '${credentialMoney(c.entryFee)} pagos',
    _ => '${credentialMoney(c.paidAmount)} de ${credentialMoney(c.entryFee)}',
  };
  if (uniform == null || !uniform.isChosen) {
    return CredentialStrip('Sua inscrição', money, CredentialGlyph.wallet);
  }
  if (stage == CredentialStage.othersShare && !c.isFree) {
    return CredentialStrip(
      'Uniforme e pagamentos',
      money,
      CredentialGlyph.shirt,
    );
  }
  final mine = c.me!.uniform;
  final deadline = uniform.deadline;
  return CredentialStrip(
    [
      'Uniforme',
      if (mine.jerseyNumber != null) '${mine.jerseyNumber}',
      mine.jerseyName?.trim().toUpperCase() ?? '',
    ].where((t) => t.isNotEmpty).join(' '),
    uniform.isOpen && deadline != null
        ? 'Dá para trocar até ${credentialWeekday(deadline)}'
        : credentialSizes(c.me!, uniform.rules),
    CredentialGlyph.shirt,
  );
}

/// "Camisa M e short P".
String credentialSizes(CredentialPerson person, CredentialUniformRules rules) {
  final shirt = person.uniform.sizeTop?.trim() ?? '';
  final shorts = person.uniform.sizeShorts?.trim() ?? '';
  return [
    if (shirt.isNotEmpty) 'Camisa $shirt',
    if (rules.hasShorts && shorts.isNotEmpty)
      '${shirt.isEmpty ? 'Short' : 'short'} $shorts',
  ].join(' e ');
}

/// "Mari e Bia", a equipe pelo nome dela.
String credentialNames(RegistrationCredential c) {
  if (c.kind == CredentialKind.team) {
    return c.teamName.trim().isEmpty ? 'Sua equipe' : c.teamName.trim();
  }
  return credentialList([for (final p in c.ordered) p.label]);
}

String _first(String name) {
  final first = name.trim().split(RegExp(r'\s+')).first;
  return first.isEmpty ? 'a pessoa' : first;
}

String _matchName(CredentialMatch match) =>
    match.isFirst ? '1º jogo' : 'Próximo jogo';

String _inDays(int days) => switch (days) {
  0 => 'hoje',
  1 => 'amanhã',
  _ => 'em $days dias',
};

String _when(RegistrationCredential c) {
  final start = c.start;
  return start == null ? c.dateLabel : credentialWeekday(start);
}

String _where(RegistrationCredential c) =>
    [c.venue, c.city].where((t) => t.trim().isNotEmpty).join(', ');

String _join(List<String?> parts) =>
    parts.nonNulls.where((t) => t.trim().isNotEmpty).join(' · ');
