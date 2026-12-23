import 'kob/kob_athletes.dart';
import 'kob/kob_category.dart';
import 'kob/kob_phases_view.dart';
import 'tournament_category_key.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';
import 'tournament_match.dart';
import 'tournament_match_card_view_model.dart';

/// Entrada mínima para calcular o pódio — desacopla a lógica do modelo
/// completo de partida (mantém os testes enxutos).
typedef PodiumMatch = ({
  String matchType,
  String? winnerId,
  String teamAId,
  String teamBId,
  bool isCompleted,
  /// Colocação da rodada King of the Court, em ordem. Vazia em duelo.
  List<String> standingTeamIds,
});

PodiumMatch podiumMatchFromMatch(TournamentMatch m) => (
      matchType: m.matchType,
      winnerId: m.winnerId,
      teamAId: m.teamAId,
      teamBId: m.teamBId,
      isCompleted: m.isCompleted,
      standingTeamIds: m.kocStandingTeamIds,
    );

/// Pódio de uma categoria, derivado dos resultados das partidas decisivas.
class CategoryPodium {
  const CategoryPodium({
    this.championTeamId,
    this.runnerUpTeamId,
    this.thirdPlaceTeamId,
  });

  final String? championTeamId;
  final String? runnerUpTeamId;
  final String? thirdPlaceTeamId;

  /// A final foi decidida (já há campeão e vice).
  bool get isDecided => championTeamId != null && runnerUpTeamId != null;

  static const empty = CategoryPodium();
}

bool _isFinalType(String matchType) {
  final t = matchType.trim().toLowerCase().replaceAll('_', ' ');
  // A rodada final do King of the Court É a decisão: a tabela dela é o pódio,
  // não existe "jogo da final".
  return t == 'final' || t == 'koc final';
}

bool _isKingOfCourtType(String matchType) =>
    matchType.trim().toLowerCase().replaceAll('_', ' ').startsWith('koc ');

bool _isThirdPlaceType(String matchType) {
  final t = matchType.trim().toLowerCase();
  return t == 'third place' || t == '3rd place' || t.contains('third');
}

String? _other(PodiumMatch m, String teamId) {
  if (m.teamAId == teamId) return m.teamBId.isNotEmpty ? m.teamBId : null;
  if (m.teamBId == teamId) return m.teamAId.isNotEmpty ? m.teamAId : null;
  return null;
}

/// Calcula o pódio a partir das partidas da categoria. Campeão e vice vêm da
/// partida "Final" (grande final); o 3º lugar, da partida "Third Place" quando
/// existe. Retorna [CategoryPodium.empty] enquanto a final não foi decidida.
CategoryPodium computeCategoryPodium(Iterable<PodiumMatch> matches) {
  PodiumMatch? finalMatch;
  PodiumMatch? thirdMatch;
  for (final m in matches) {
    if (_isFinalType(m.matchType)) {
      finalMatch = m;
    } else if (_isThirdPlaceType(m.matchType)) {
      thirdMatch = m;
    }
  }

  if (finalMatch == null || !finalMatch.isCompleted) {
    return CategoryPodium.empty;
  }

  // King of the Court: o pódio inteiro sai da TABELA da rodada final, incluindo
  // o 3º lugar — não há disputa de 3º porque não há eliminação.
  if (_isKingOfCourtType(finalMatch.matchType)) {
    final order = finalMatch.standingTeamIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList();
    if (order.length < 2) return CategoryPodium.empty;
    return CategoryPodium(
      championTeamId: order[0],
      runnerUpTeamId: order[1],
      thirdPlaceTeamId: order.length > 2 ? order[2] : null,
    );
  }

  final winner = finalMatch.winnerId?.trim() ?? '';
  if (winner.isEmpty) return CategoryPodium.empty;

  final third = thirdMatch?.winnerId?.trim() ?? '';
  return CategoryPodium(
    championTeamId: winner,
    runnerUpTeamId: _other(finalMatch, winner),
    thirdPlaceTeamId:
        thirdMatch != null && thirdMatch.isCompleted && third.isNotEmpty
            ? third
            : null,
  );
}

/// Conveniência para chamadores que têm a lista de [TournamentMatch].
CategoryPodium computeCategoryPodiumFromMatches(
        Iterable<TournamentMatch> matches) =>
    computeCategoryPodium(matches.map(podiumMatchFromMatch));

/// Um degrau do pódio já resolvido para a tela: colocação, equipe e prêmio.
class TournamentPodiumPlace {
  const TournamentPodiumPlace({
    required this.place,
    required this.teamId,
    required this.teamName,
    this.prizeValue = 0,
    this.players = const [],
  });

  /// 1, 2 ou 3.
  final int place;
  final String teamId;

  /// Nome da dupla/equipe; cai no id quando o card não trouxe rótulo.
  final String teamName;

  /// Prêmio configurado para a colocação, em reais. 0 = sem prêmio declarado.
  final double prizeValue;

  /// Atletas da equipe, com nome e foto — é o que a tela desenha sob o degrau.
  /// Vazio quando a partida não resolveu a equipe.
  final List<TournamentMatchCardPlayerViewModel> players;
}

/// Pódio de UMA categoria do torneio, pronto para renderizar.
///
/// Categoria sem final decidida vem com [places] vazio em vez de sumir da
/// lista: o atleta precisa ver que a categoria dele existiu e ainda não tem
/// resultado, e não a ausência silenciosa dela.
class TournamentCategoryPodium {
  const TournamentCategoryPodium({
    required this.categoryId,
    required this.categoryName,
    required this.places,
  });

  final String categoryId;
  final String categoryName;
  final List<TournamentPodiumPlace> places;

  bool get isDecided => places.isNotEmpty;
}

double _prizeValueFor(List<TournamentCategoryPrize> prizes, int place) {
  for (final p in prizes) {
    if (p.position.trim() == '$place') return p.value;
  }
  return 0;
}

/// O lado (equipe) de um card que corresponde a [teamId], ou `null`.
TournamentMatchCardTeamViewModel? _sideFor(
  Iterable<TournamentMatchCardViewModel> cards,
  String teamId,
) {
  for (final card in cards) {
    if (card.match.teamAId == teamId) return card.teamA;
    if (card.match.teamBId == teamId) return card.teamB;
  }
  return null;
}

/// O pódio de cada categoria do torneio, na ordem em que as categorias são
/// oferecidas.
///
/// Recebe os CARDS, não as partidas cruas, porque é o enriquecimento que
/// carrega nome e foto de cada atleta — sem ele o pódio só teria o rótulo da
/// dupla.
///
/// O agrupamento por `categoryId` é o ponto crítico: rodar
/// [computeCategoryPodium] sobre as partidas do torneio inteiro faria a final
/// de uma categoria sobrescrever a da outra (ver [computeCategoryPodium], que
/// guarda só a última partida "Final" que encontra). Partida legada guarda o
/// NOME da categoria no `categoryId`: [offerForCategoryKey] cobre os dois.
List<TournamentCategoryPodium> tournamentPodiumsByCategory({
  required List<TournamentCategoryOffer> categories,
  required List<TournamentMatchCardViewModel> cards,
}) {
  return [
    for (final category in categories)
      _podiumForCategory(
        category,
        cards
            .where(
              (c) => identical(
                offerForCategoryKey(categories, c.match.categoryId),
                category,
              ),
            )
            .toList(),
      ),
  ];
}

/// Pódio do Rei/Rainha da Praia: três ATLETAS, não três duplas. Quem leva o
/// título é a finalista do lado vencedor; a parceira que ela escolheu para a
/// final não sobe ao pódio por isso.
TournamentCategoryPodium _kingOfBeachPodiumForCategory(
  TournamentCategoryOffer category,
  List<TournamentMatchCardViewModel> categoryCards,
) {
  final podium = buildKobPhasesView(
    state: category.kob ?? const KobCategoryState(config: KobConfig.fallback),
    categoryMatches: [for (final card in categoryCards) card.match],
  ).podium;
  final athletes = KobAthletes.fromCards(categoryCards);
  final byPlace = <int, String?>{
    1: podium?.champion,
    2: podium?.runnerUp,
    3: podium?.third,
  };

  return TournamentCategoryPodium(
    categoryId: category.id,
    categoryName: category.name,
    places: [
      for (final entry in byPlace.entries)
        if ((entry.value ?? '').isNotEmpty)
          TournamentPodiumPlace(
            place: entry.key,
            teamId: entry.value!,
            teamName: athletes.nameOf(entry.value!),
            prizeValue: _prizeValueFor(category.prizes, entry.key),
            players: [
              if (athletes.playerOf(entry.value!) case final player?) player,
            ],
          ),
    ],
  );
}

TournamentCategoryPodium _podiumForCategory(
  TournamentCategoryOffer category,
  List<TournamentMatchCardViewModel> categoryCards,
) {
  if (category.isKingOfBeach) {
    return _kingOfBeachPodiumForCategory(category, categoryCards);
  }
  final podium = computeCategoryPodiumFromMatches(
    categoryCards.map((c) => c.match),
  );
  final byPlace = <int, String?>{
    1: podium.championTeamId,
    2: podium.runnerUpTeamId,
    3: podium.thirdPlaceTeamId,
  };

  return TournamentCategoryPodium(
    categoryId: category.id,
    categoryName: category.name,
    places: [
      for (final entry in byPlace.entries)
        if ((entry.value?.trim() ?? '').isNotEmpty)
          _placeFor(category, categoryCards, entry.key, entry.value!.trim()),
    ],
  );
}

TournamentPodiumPlace _placeFor(
  TournamentCategoryOffer category,
  List<TournamentMatchCardViewModel> categoryCards,
  int place,
  String teamId,
) {
  final side = _sideFor(categoryCards, teamId);
  final label = side?.displayName.trim() ?? '';

  return TournamentPodiumPlace(
    place: place,
    teamId: teamId,
    teamName: label.isNotEmpty ? label : teamId,
    prizeValue: _prizeValueFor(category.prizes, place),
    players: side?.players ?? const [],
  );
}

/// Categoria de entrada da tela: a primeira com pódio decidido, senão a
/// primeira da lista.
///
/// Abrir numa categoria vazia quando existe outra já premiada faria a tela
/// parecer quebrada — o pódio é a vitrine, tem que abrir mostrando alguém.
String defaultPodiumCategoryId(List<TournamentCategoryPodium> podiums) {
  if (podiums.isEmpty) return '';
  for (final p in podiums) {
    if (p.isDecided) return p.categoryId;
  }
  return podiums.first.categoryId;
}

/// A tela de pódio está liberada?
///
/// Torneio terminal (concluído/encerrado) abre o pódio mesmo sem nada decidido
/// — é o resultado que ficou registrado. E uma final já decidida abre antes
/// disso, porque o organizador que esquece de fechar o evento no painel é
/// rotina, e o pódio não pode ficar refém desse clique.
///
/// [isCancelled] é a exceção: cancelado também cai em `ended`, mas torneio
/// cancelado não tem pódio — só aparece se alguma final chegou a ser jogada.
bool tournamentPodiumAvailable({
  required TournamentListingStatus status,
  required List<TournamentCategoryPodium> podiums,
  bool isCancelled = false,
}) {
  final anyDecided = podiums.any((p) => p.isDecided);
  if (isCancelled) return anyDecided;
  return isTournamentTerminal(status) || anyDecided;
}
