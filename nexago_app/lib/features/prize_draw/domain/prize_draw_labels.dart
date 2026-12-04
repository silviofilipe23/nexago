/// Textos das telas do sorteio (português, prontos para a UI).
library;

import 'prize_draw.dart';
import 'prize_draw_entry.dart';

/// `47` → `047` (o telão mostra três dígitos).
String formatLuckyNumber(int number) => number.toString().padLeft(3, '0');

String eligibilityLabel(PrizeEligibility eligibility) => switch (eligibility) {
      PrizeEligibility.all => 'Aberto a todos',
      PrizeEligibility.registered => 'Só inscritos',
    };

String requirementCountLabel(int count) =>
    count == 1 ? '1 requisito' : '$count requisitos';

/// "3 unidades · 134 na lista".
String prizeMetaLabel(Prize prize, int entrants) {
  final units = prize.remainingUnits;
  final unitsLabel = units == 1 ? '1 unidade' : '$units unidades';
  return '$unitsLabel · $entrants na lista';
}

String joinAllLabel(int count) => count == 0
    ? 'Você está nos brindes sem requisito'
    : 'Participar de todos que posso ($count)';

String missingRequirementsLabel(int missing) =>
    missing == 1 ? 'Falta 1 requisito' : 'Faltam $missing requisitos';

/// "4 brindes esperando um dono" (card do detalhe do torneio).
String prizeDrawHeadline(int prizeCount) => prizeCount == 1
    ? '1 brinde esperando um dono'
    : '$prizeCount brindes esperando um dono';

/// "2 abertos a todos · 2 só inscritos" (sem a parte que for zero).
String prizeDrawEligibilitySummary(List<Prize> prizes) {
  final open = prizes.where((p) => p.eligibility == PrizeEligibility.all);
  final registered = prizes.length - open.length;
  return [
    if (open.isNotEmpty)
      open.length == 1 ? '1 aberto a todos' : '${open.length} abertos a todos',
    if (registered > 0)
      registered == 1 ? '1 só inscritos' : '$registered só inscritos',
  ].join(' · ');
}

String youAreInLabel(int count) =>
    count == 1 ? 'Você está em 1 brinde' : 'Você está em $count brindes';

/// O pedido do apoiador, em uma frase.
String requirementTitle(PrizeRequirement requirement) {
  final handle = requirement.handle;
  return switch (requirement.type) {
    PrizeRequirementType.follow => handle == null
        ? 'Seguir o apoiador no Instagram'
        : 'Seguir $handle no Instagram',
    PrizeRequirementType.postTag => handle == null
        ? 'Postar um story do torneio marcando o apoiador'
        : 'Postar um story do torneio marcando $handle',
    PrizeRequirementType.comment => handle == null
        ? 'Comentar no post do apoiador'
        : 'Comentar no post de $handle',
    PrizeRequirementType.custom => requirement.text ?? 'Requisito do apoiador',
  };
}

/// Observação do organizador embaixo do título (não em `custom`, onde o
/// texto já é o título).
String? requirementNote(PrizeRequirement requirement) =>
    requirement.type == PrizeRequirementType.custom ? null : requirement.text;

/// Botão de declarar ("Já sigo", "Já postei"…).
String requirementDeclareLabel(PrizeRequirementType type) => switch (type) {
      PrizeRequirementType.follow => 'Já sigo',
      PrizeRequirementType.postTag => 'Já postei',
      PrizeRequirementType.comment => 'Já comentei',
      PrizeRequirementType.custom => 'Já fiz',
    };

String awardStatusLabel(PrizeAwardStatus status) => switch (status) {
      PrizeAwardStatus.pending => 'Aguardando',
      PrizeAwardStatus.delivered => 'Retirado',
      PrizeAwardStatus.absent => 'Ausente',
      PrizeAwardStatus.unmet => 'Não cumpriu',
    };

/// O que aconteceu com um prêmio que deixou de valer.
String lostWinMessage(PrizeAwardStatus status, String prizeName) =>
    switch (status) {
      PrizeAwardStatus.absent =>
        'Você foi sorteado em "$prizeName", mas não estava na mesa da '
            'organização. O brinde foi sorteado de novo.',
      PrizeAwardStatus.unmet =>
        'Você foi sorteado em "$prizeName", mas a organização marcou que um '
            'requisito do apoiador não foi cumprido. O brinde foi sorteado '
            'de novo.',
      _ => '',
    };

String rejectionMessage(JoinRejectionReason reason) => switch (reason) {
      JoinRejectionReason.notRegistered =>
        'Este brinde é só para quem tem inscrição paga no torneio.',
      JoinRejectionReason.missingRequirements =>
        'Faltou declarar um requisito do apoiador.',
      JoinRejectionReason.missingInstagram => 'Informe seu @ no Instagram.',
      JoinRejectionReason.notPublished =>
        'Este brinde não está mais disponível.',
      JoinRejectionReason.closed => 'O sorteio já foi encerrado.',
      JoinRejectionReason.unknown => 'Não foi possível entrar neste brinde.',
    };

/// "Oferecido por X" (ou `null` sem apoiador).
String? sponsorLabel(Prize prize) {
  final sponsor = prize.sponsorName;
  return sponsor == null ? null : 'Oferecido por $sponsor';
}

const List<String> _weekdays = [
  'Seg',
  'Ter',
  'Qua',
  'Qui',
  'Sex',
  'Sáb',
  'Dom'
];

/// "Sáb · 18:00" no fuso do aparelho (o `drawAt` é informativo).
String drawAtLabel(DateTime drawAt) {
  final local = drawAt.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${_weekdays[local.weekday - 1]} · $hh:$mm';
}

/// Linha de baixo do cabeçalho: "Open de Verão · sorteio sáb 18:00".
String prizeDrawSubtitle(String tournamentName, DateTime? drawAt) {
  final parts = [
    if (tournamentName.trim().isNotEmpty) tournamentName.trim(),
    if (drawAt != null)
      'sorteio ${drawAtLabel(drawAt).toLowerCase().replaceAll(' · ', ' ')}',
  ];
  return parts.join(' · ');
}

/// Rodapé da lista com as regras ligadas pelo organizador.
String rulesFootnote(PrizeDrawRules rules, {required bool anyRequirements}) {
  final presence = rules.requirePresence
      ? anyRequirements
          ? 'É preciso estar presente e cumprir os requisitos do apoiador '
              'para retirar.'
          : 'É preciso estar presente para retirar.'
      : anyRequirements
          ? 'É preciso cumprir os requisitos do apoiador para retirar.'
          : '';
  return [
    if (rules.onePrizePerAthlete)
      'Cada atleta ganha no máximo um brinde neste sorteio.',
    if (presence.isNotEmpty) presence,
  ].join(' ');
}
