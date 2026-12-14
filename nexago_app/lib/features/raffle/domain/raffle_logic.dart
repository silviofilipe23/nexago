/// Regras de tela do sorteio nexaGO derivadas do doc + entrada + checagem.
/// O servidor é a autoridade (o `joinRaffle` recusa com `reason`); aqui só
/// decidimos o que mostrar antes de tentar.
library;

import '../../../core/deep_link/app_domains.dart';
import '../../prize_draw/domain/prize_draw_logic.dart'
    show normalizeInstagramHandle;
import 'raffle.dart';
import 'raffle_entry.dart';

export '../../prize_draw/domain/prize_draw_logic.dart'
    show normalizeInstagramHandle;

/// O que a tela do sorteio mostra.
enum RaffleViewState {
  /// Cancelado pela equipe (com o motivo).
  cancelled,

  /// Sorteado e o atleta está entre os ganhadores que valem.
  won,

  /// Sorteado: o resultado público.
  drawn,

  /// Já entrou: número da sorte, chances e convite.
  participating,

  /// Inscrições encerradas sem o atleta, esperando o sorteio.
  closed,

  /// Aberto: requisitos e "Participar".
  open,

  /// Modo "todo mundo" antes do sorteio: sem inscrição, a checagem diz se o
  /// atleta está concorrendo.
  everyone,

  /// Modo "atletas escolhidos" antes do sorteio, sem entrada: o atleta não
  /// foi escolhido pela equipe (o sorteio é só para convidados).
  notSelected,
}

/// Inscrições abertas agora (o servidor recusa com `closed` depois do prazo).
bool raffleAcceptsEntries(Raffle raffle, DateTime now) {
  if (raffle.status != RaffleStatus.open) return false;
  final closesAt = raffle.closesAt;
  return closesAt == null || now.isBefore(closesAt);
}

RaffleViewState raffleViewState({
  required Raffle raffle,
  required RaffleEntry? entry,
  required String uid,
  required DateTime now,
}) {
  switch (raffle.status) {
    case RaffleStatus.cancelled:
      return RaffleViewState.cancelled;
    case RaffleStatus.drawn:
      return myStandingWins(raffle, uid).isEmpty
          ? RaffleViewState.drawn
          : RaffleViewState.won;
    case RaffleStatus.draft:
    case RaffleStatus.open:
    case RaffleStatus.closed:
      if (raffle.isEveryone) return RaffleViewState.everyone;
      if (entry != null) return RaffleViewState.participating;
      if (raffle.isSelected) return RaffleViewState.notSelected;
      return raffleAcceptsEntries(raffle, now)
          ? RaffleViewState.open
          : RaffleViewState.closed;
  }
}

/// Ganhos do atleta que valem (desclassificado sai).
List<RaffleWinner> myStandingWins(Raffle raffle, String uid) {
  if (uid.isEmpty) return const [];
  return List.unmodifiable(
    raffle.winners.where((w) => w.uid == uid && w.stands),
  );
}

/// Um prêmio com os ganhadores que valem, na ordem dos prêmios.
class RafflePrizeResult {
  const RafflePrizeResult({required this.prize, required this.winners});

  final RafflePrize prize;
  final List<RaffleWinner> winners;
}

List<RafflePrizeResult> raffleResultsByPrize(Raffle raffle) {
  return List.unmodifiable(
    [
      for (final prize in raffle.prizes)
        RafflePrizeResult(
          prize: prize,
          winners: List.unmodifiable(
            raffle.winners.where((w) => w.prizeId == prize.id && w.stands),
          ),
        ),
    ].where((r) => r.winners.isNotEmpty),
  );
}

/// Foto do topo: a capa; sem capa, a do primeiro prêmio que tiver uma.
String? raffleCoverImage(Raffle raffle) {
  final cover = raffle.coverUrl;
  if (cover != null) return cover;
  for (final prize in raffle.prizes) {
    final image = prize.imageUrl;
    if (image != null) return image;
  }
  return null;
}

/// Link pessoal de indicação do atleta.
String raffleReferralLink(Raffle raffle, RaffleEntry entry) =>
    AppShareLinks.raffle(raffle.id, refCode: entry.refCode);

/// O que oferecer quando um requisito automático não foi cumprido.
enum RaffleRequirementAction {
  completeProfile,
  editProfile,
  findTournaments,
  bookCourt,

  /// `app_installed` não cumprido: o token só existe com notificação ligada.
  enableNotifications,
  none,
}

RaffleRequirementAction raffleRequirementAction(RaffleRequirementKind kind) =>
    switch (kind) {
      RaffleRequirementKind.profileComplete ||
      RaffleRequirementKind.phoneVerified =>
        RaffleRequirementAction.completeProfile,
      RaffleRequirementKind.sport ||
      RaffleRequirementKind.location ||
      RaffleRequirementKind.gender => RaffleRequirementAction.editProfile,
      RaffleRequirementKind.minTournaments =>
        RaffleRequirementAction.findTournaments,
      RaffleRequirementKind.minBookings => RaffleRequirementAction.bookCourt,
      _ => RaffleRequirementAction.none,
    };

/// Automáticos que a checagem marcou como não cumpridos.
List<RaffleRequirement> unmetAutomaticRequirements(
  Raffle raffle,
  RaffleEligibility? eligibility,
) {
  if (eligibility == null) return const [];
  return List.unmodifiable(
    raffle.automaticRequirements.where(
      (r) => eligibility.checkFor(r.id)?.met == false,
    ),
  );
}

/// Modo "todo mundo": cumpre os requisitos mas o cadastro não foi concluído
/// (o servidor só põe na lista quem tem cadastro concluído).
bool raffleEveryoneProfileIncomplete(RaffleEligibility eligibility) =>
    eligibility.eligible && !eligibility.participating;

/// Modo "todo mundo": automáticos não cumpridos + app não encontrado +
/// cadastro não concluído.
int raffleEveryoneMissingCount(Raffle raffle, RaffleEligibility eligibility) {
  final unmet = unmetAutomaticRequirements(raffle, eligibility).length;
  final app = eligibility.appInstalledCheck?.met == false ? 1 : 0;
  final profile = raffleEveryoneProfileIncomplete(eligibility) ? 1 : 0;
  return unmet + app + profile;
}

/// Quanto falta para o "Participar": automáticos não cumpridos + declarados
/// sem confirmação + o @ do Instagram (quando pedido e inválido).
int raffleMissingCount({
  required Raffle raffle,
  required RaffleEligibility? eligibility,
  required Set<String> declared,
  required String instagramInput,
}) {
  final unmet = unmetAutomaticRequirements(raffle, eligibility).length;
  final undeclared = raffle.declaredRequirements
      .where((r) => !declared.contains(r.id))
      .length;
  final instagram =
      raffle.needsInstagram && normalizeInstagramHandle(instagramInput) == null
      ? 1
      : 0;
  return unmet + undeclared + instagram;
}

/// "Participar" liberado: checagem carregada e nada faltando. Só existe na
/// modalidade com inscrição (`signup`).
bool canJoinRaffle({
  required Raffle raffle,
  required RaffleEligibility? eligibility,
  required Set<String> declared,
  required String instagramInput,
  required DateTime now,
}) {
  if (!raffle.hasSignup || eligibility == null) return false;
  if (!raffleAcceptsEntries(raffle, now)) return false;
  return raffleMissingCount(
        raffle: raffle,
        eligibility: eligibility,
        declared: declared,
        instagramInput: instagramInput,
      ) ==
      0;
}

/// Link do "Abrir Instagram": o post do requisito ou o perfil do @.
String? raffleInstagramLink(RaffleRequirement requirement) {
  final url = requirement.url;
  if (url != null && url.startsWith('http')) return url;
  final handle = normalizeInstagramHandle(requirement.handle);
  if (handle == null) return null;
  return 'https://instagram.com/${handle.substring(1)}';
}

/// Lista: abertos primeiro (o que encerra antes em cima), depois os
/// encerrados e os sorteados (o mais recente em cima).
List<Raffle> sortRafflesForList(Iterable<Raffle> raffles) {
  int rank(Raffle r) => switch (r.status) {
    RaffleStatus.open => 0,
    RaffleStatus.closed => 1,
    _ => 2,
  };
  int millis(DateTime? date) => date?.millisecondsSinceEpoch ?? 0;
  final sorted = [...raffles]
    ..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      if (a.status == RaffleStatus.open) {
        return millis(a.closesAt).compareTo(millis(b.closesAt));
      }
      return millis(
        b.drawnAt ?? b.closesAt,
      ).compareTo(millis(a.drawnAt ?? a.closesAt));
    });
  return List.unmodifiable(sorted);
}
