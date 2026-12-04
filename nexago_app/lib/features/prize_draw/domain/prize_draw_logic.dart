/// Regras de tela do sorteio derivadas do doc + entrada. O servidor é a
/// autoridade (o `joinPrizeDraw` recusa com `reason`); aqui só decidimos o
/// que mostrar antes de tentar.
library;

import 'prize_draw.dart';
import 'prize_draw_entry.dart';

/// Estado de um brinde na lista do atleta.
enum PrizeTileState {
  /// Ganhou e o award segue valendo (`pending`/`delivered`).
  won,

  /// Já está na lista do brinde.
  joined,

  /// Só inscritos, e o atleta não tem inscrição paga.
  locked,

  /// Sorteio encerrado ou sem unidade sobrando: nada a fazer.
  closed,

  /// Tem requisito do apoiador: abre a tela de requisitos.
  needsRequirements,

  /// Participar em um toque.
  open,
}

/// Inscrição paga em alguma categoria, fora da lista de espera — o mesmo
/// critério do servidor (`isPaid === true && waitlist !== true`).
bool isRegisteredForPrizeDraw({
  required Map<String, bool> paidByCategoryId,
  required Map<String, bool> waitlistByCategoryId,
}) {
  return paidByCategoryId.entries.any(
    (e) => e.value && waitlistByCategoryId[e.key] != true,
  );
}

/// O card do detalhe do torneio só aparece com sorteio aberto e ao menos um
/// brinde publicado.
bool shouldShowPrizeDrawCard(PrizeDraw? draw) {
  if (draw == null || draw.status == PrizeDrawStatus.draft) return false;
  return draw.publishedPrizes.isNotEmpty;
}

/// Entrar ainda é possível (o servidor recusa com `closed` depois).
bool prizeDrawAcceptsEntries(PrizeDraw draw) =>
    draw.status == PrizeDrawStatus.open || draw.status == PrizeDrawStatus.live;

bool _hasStandingWin(Prize prize, PrizeDrawEntry? entry) {
  if (entry == null) return false;
  return entry.wins.any((win) {
    if (win.prizeId != prize.id) return false;
    return prize.awardAt(win.awardIndex)?.status.holdsUnit ?? false;
  });
}

PrizeTileState prizeTileState({
  required PrizeDraw draw,
  required Prize prize,
  required PrizeDrawEntry? entry,
  required bool isRegistered,
}) {
  if (_hasStandingWin(prize, entry)) return PrizeTileState.won;
  if (entry?.isIn(prize.id) ?? false) return PrizeTileState.joined;
  if (prize.eligibility == PrizeEligibility.registered && !isRegistered) {
    return PrizeTileState.locked;
  }
  if (!prizeDrawAcceptsEntries(draw) || prize.remainingUnits == 0) {
    return PrizeTileState.closed;
  }
  if (prize.hasRequirements) return PrizeTileState.needsRequirements;
  return PrizeTileState.open;
}

/// "Participar de todos que posso": só os de um toque — os com requisito
/// ficam de fora (precisam da declaração na tela própria).
List<String> oneTapJoinablePrizeIds({
  required PrizeDraw draw,
  required PrizeDrawEntry? entry,
  required bool isRegistered,
}) {
  return List.unmodifiable([
    for (final prize in draw.publishedPrizes)
      if (prizeTileState(
            draw: draw,
            prize: prize,
            entry: entry,
            isRegistered: isRegistered,
          ) ==
          PrizeTileState.open)
        prize.id,
  ]);
}

final RegExp _handlePattern = RegExp(r'^[A-Za-z0-9._]{1,30}$');

/// `@perfil` normalizado a partir do que o atleta digitou ("perfil",
/// "@perfil", "instagram.com/perfil/"); `null` quando não é um @ válido.
String? normalizeInstagramHandle(String? raw) {
  var value = raw?.trim() ?? '';
  final urlMatch = RegExp(
    r'instagram\.com/([^/?#\s]+)',
    caseSensitive: false,
  ).firstMatch(value);
  if (urlMatch != null) value = urlMatch.group(1) ?? '';
  value = value.replaceFirst(RegExp(r'^@+'), '').replaceAll('/', '');
  if (!_handlePattern.hasMatch(value)) return null;
  return '@$value';
}

/// Requisitos que faltam declarar no brinde.
int missingRequirementCount(Prize prize, Set<String> declared) =>
    prize.requirements.where((r) => !declared.contains(r.id)).length;

/// "Confirmar e participar" só com tudo declarado e um @ válido.
bool canConfirmRequirements({
  required Prize prize,
  required Set<String> declared,
  required String instagramInput,
}) {
  return missingRequirementCount(prize, declared) == 0 &&
      normalizeInstagramHandle(instagramInput) != null;
}

/// Link do "Abrir Instagram": o post do requisito ou o perfil do @.
String? instagramLinkFor(PrizeRequirement requirement) {
  final url = requirement.url;
  if (url != null && url.startsWith('http')) return url;
  final handle = normalizeInstagramHandle(requirement.handle);
  if (handle == null) return null;
  return 'https://instagram.com/${handle.substring(1)}';
}
