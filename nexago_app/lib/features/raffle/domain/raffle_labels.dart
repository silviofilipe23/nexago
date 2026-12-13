/// Textos das telas do sorteio nexaGO (português, prontos para a UI). Os
/// rótulos dos requisitos seguem a tabela do contrato, iguais nos três
/// clientes (app, portal e backoffice).
library;

import '../../../core/sports/sport_catalog.dart';
import 'raffle.dart';
import 'raffle_entry.dart';

/// Número da sorte com 4 dígitos: `427` → `0427`.
String formatRaffleLuckyNumber(int number) => number.toString().padLeft(4, '0');

String _two(int value) => value.toString().padLeft(2, '0');

/// `dd/mm/aaaa` no fuso do aparelho.
String raffleDateLabel(DateTime date) {
  final local = date.toLocal();
  return '${_two(local.day)}/${_two(local.month)}/${local.year}';
}

/// `dd/mm` no fuso do aparelho.
String raffleShortDateLabel(DateTime date) {
  final local = date.toLocal();
  return '${_two(local.day)}/${_two(local.month)}';
}

/// "20/12, às 20h" (ou "às 20h30").
String raffleDateTimeLabel(DateTime date) {
  final local = date.toLocal();
  final minutes = local.minute == 0 ? '' : _two(local.minute);
  return '${raffleShortDateLabel(local)}, às ${local.hour}h$minutes';
}

/// "A, B ou C".
String _joinWithOr(List<String> items) {
  if (items.isEmpty) return '';
  if (items.length == 1) return items.single;
  final head = items.sublist(0, items.length - 1).join(', ');
  return '$head ou ${items.last}';
}

String _plural(int count, String one, String many) =>
    '$count ${count == 1 ? one : many}';

/// Rótulo do requisito (tabela do contrato).
String raffleRequirementLabel(RaffleRequirement requirement) {
  final handle = requirement.handle ?? '';
  return switch (requirement.kind) {
    RaffleRequirementKind.profileComplete => 'Ter cadastro completo no nexaGO',
    RaffleRequirementKind.phoneVerified => 'Ter o telefone verificado',
    RaffleRequirementKind.sport =>
      'Jogar ${_joinWithOr([for (final code in requirement.sports) SportCatalog.labelOf(code) ?? code])}',
    RaffleRequirementKind.location => _locationLabel(requirement),
    RaffleRequirementKind.minTournaments =>
      'Ter jogado ${_plural(requirement.min ?? 1, 'torneio', 'torneios')} '
          'pelo nexaGO',
    RaffleRequirementKind.minBookings =>
      'Ter feito ${_plural(requirement.min ?? 1, 'reserva', 'reservas')} '
          'de quadra pelo nexaGO',
    RaffleRequirementKind.accountBefore => switch (requirement.before) {
      final DateTime before =>
        'Ter conta no nexaGO criada até ${raffleDateLabel(before)}',
      null => 'Ter conta no nexaGO',
    },
    RaffleRequirementKind.gender => switch (requirement.gender) {
      'F' => 'Ser do gênero feminino no cadastro',
      'M' => 'Ser do gênero masculino no cadastro',
      _ => 'Ter o gênero informado no cadastro',
    },
    RaffleRequirementKind.follow => 'Seguir $handle'.trim(),
    RaffleRequirementKind.postTag => 'Postar e marcar $handle'.trim(),
    RaffleRequirementKind.comment =>
      requirement.url == null
          ? 'Comentar no post'
          : 'Comentar no post (${requirement.url})',
    RaffleRequirementKind.custom => requirement.text ?? '',
  };
}

String _locationLabel(RaffleRequirement requirement) {
  final state = requirement.state ?? '';
  final city = requirement.city;
  if (city != null) return 'Morar em $city/$state';
  return 'Morar no $state';
}

/// Observação da equipe embaixo do rótulo (não em `custom`, onde o texto já
/// é o rótulo).
String? raffleRequirementNote(RaffleRequirement requirement) =>
    requirement.kind == RaffleRequirementKind.custom ? null : requirement.text;

/// "3 prêmios" (pela soma das quantidades).
String rafflePrizeCountLabel(Raffle raffle) =>
    _plural(raffle.prizeUnits, 'prêmio', 'prêmios');

/// "3 prêmios · até 20/12 · sorteio 21/12".
String raffleSummaryLabel(Raffle raffle) {
  final closesAt = raffle.closesAt;
  final drawAt = raffle.drawAt;
  return [
    rafflePrizeCountLabel(raffle),
    if (closesAt != null) 'até ${raffleShortDateLabel(closesAt)}',
    if (drawAt != null) 'sorteio ${raffleShortDateLabel(drawAt)}',
  ].join(' · ');
}

/// Tempo até o fim das inscrições: "Encerra em 3 dias", "Encerra em 5 h",
/// "Encerra em 12 min"; `null` quando já passou.
String? raffleCountdownLabel(DateTime closesAt, DateTime now) {
  final left = closesAt.difference(now);
  if (left.isNegative || left == Duration.zero) return null;
  if (left.inDays >= 1) {
    return 'Encerra em ${_plural(left.inDays, 'dia', 'dias')}';
  }
  if (left.inHours >= 1) return 'Encerra em ${left.inHours} h';
  final minutes = left.inMinutes < 1 ? 1 : left.inMinutes;
  return 'Encerra em $minutes min';
}

String raffleStatusLabel(RaffleStatus status) => switch (status) {
  RaffleStatus.open => 'Aberto',
  RaffleStatus.closed => 'Encerrado',
  RaffleStatus.drawn => 'Resultado',
  RaffleStatus.cancelled => 'Cancelado',
  RaffleStatus.draft => 'Rascunho',
};

/// "1 unidade" / "3 unidades".
String rafflePrizeQuantityLabel(RafflePrize prize) =>
    prize.quantity == 1 ? '1 unidade' : '${prize.quantity} unidades';

String? raffleSponsorLabel(RafflePrize prize) {
  final sponsor = prize.sponsorName;
  return sponsor == null ? null : 'Oferecido por $sponsor';
}

String raffleMissingLabel(int missing) =>
    missing == 1 ? 'Falta 1 requisito' : 'Faltam $missing requisitos';

/// "1 por participar + 2 de amigos que entraram pelo seu link."
String raffleTicketsExplanation(RaffleEntry entry) {
  final bonus = entry.bonusTickets;
  if (bonus == 0) return '1 por participar.';
  return '1 por participar + $bonus de amigos que entraram pelo seu link.';
}

/// "Ainda dá para ganhar mais 8." — `null` sem indicação ou no teto.
String? raffleBonusLeftLabel(Raffle raffle, RaffleEntry entry) {
  if (!raffle.referral.enabled) return null;
  final left = raffle.referral.maxBonusTickets - entry.bonusTickets;
  if (left <= 0) return 'Você chegou ao máximo de chances extras.';
  return 'Ainda dá para ganhar mais $left.';
}

/// "Cada amigo que entrar pelo seu link vale 2 chances."
String raffleReferralRuleLabel(RaffleReferral referral) {
  final per = referral.ticketsPerReferral;
  return per == 1
      ? 'Cada amigo que entrar pelo seu link vale 1 chance a mais.'
      : 'Cada amigo que entrar pelo seu link vale $per chances a mais.';
}

/// Frase da recusa do `joinRaffle`.
String raffleJoinRejectionMessage(RaffleJoinRejection reason) =>
    switch (reason) {
      RaffleJoinRejection.notOpen => 'Este sorteio não está aberto.',
      RaffleJoinRejection.closed =>
        'As inscrições deste sorteio já encerraram.',
      RaffleJoinRejection.requirementsUnmet =>
        'Você ainda não cumpre todos os requisitos.',
      RaffleJoinRejection.missingDeclarations =>
        'Confirme todos os requisitos para entrar.',
      RaffleJoinRejection.missingInstagram =>
        'Informe seu @ do Instagram para a equipe conferir.',
      RaffleJoinRejection.noSignupNeeded =>
        'Este sorteio vale para todos os atletas: não precisa se inscrever.',
      RaffleJoinRejection.inviteOnly => raffleSelectedOnlyInvitedMessage,
    };

// ── Modo "todo mundo" ──────────────────────────────────────────────────────

/// Etiqueta da modalidade na lista.
String raffleEntryModeLabel(RaffleEntryMode mode) => switch (mode) {
  RaffleEntryMode.everyone => 'Todo mundo',
  RaffleEntryMode.signup => 'Inscrição',
  RaffleEntryMode.selected => 'Atletas escolhidos',
};

// ── Modo "atletas escolhidos" ──────────────────────────────────────────────

/// Quem não foi escolhido (e a recusa `invite_only`), igual ao portal.
const String raffleSelectedOnlyInvitedMessage =
    'Este sorteio é só para atletas convidados pela equipe nexaGO.';

/// Aviso no card do número da sorte de quem a equipe escolheu.
const String raffleSelectedIncludedNotice =
    'Você foi incluído neste sorteio pela equipe nexaGO.';

/// Rótulo do item `app_installed` da checagem (igual ao do portal).
const String raffleAppInstalledLabel = 'Ter o app nexaGO instalado';

/// Dica quando o servidor não acha o app: o token só é gravado com a
/// permissão de notificação concedida e o push ligado nas preferências (o
/// app apaga o token quando a permissão é negada).
const String raffleAppInstalledHint =
    'O nexaGO só registra este celular com as notificações permitidas. '
    'Permita as notificações do app (e deixe o push ligado) e abra o app de '
    'novo com sua conta.';

const String raffleEveryoneExplanation =
    'Este sorteio vale para todos os atletas ativos com o app instalado — '
    'não precisa se inscrever.';

/// Antes do sorteio: "Vale para todos"; depois: "Concorreram 312 atletas".
/// `null` no modo com inscrição (a tela segue como sempre).
String? raffleParticipationLabel(Raffle raffle) {
  if (!raffle.isEveryone) return null;
  final count = raffle.drawEntrantCount;
  if (raffle.status != RaffleStatus.drawn || count == null) {
    return 'Vale para todos';
  }
  return count == 1 ? 'Concorreu 1 atleta' : 'Concorreram $count atletas';
}
