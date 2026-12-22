import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/tournament_inscriptions_repository.dart';
import '../athlete_tournament_day_providers.dart';
import '../kob/kob_category.dart';
import '../tournament_detail_logic.dart';
import '../tournament_discovery_models.dart';
import '../tournament_discovery_providers.dart';
import '../tournament_matches_logic.dart';
import 'focus_campaign_ended.dart';
import 'focus_category_logic.dart';

/// NOTA: NÃO existe um `focusMatchesProvider` aqui de propósito.
///
/// A primeira versão criou um `StreamProvider.family` sobre
/// `watchByTournament` — e isso era um SEGUNDO listener na mesma coleção que
/// `tournamentMatchCardsProvider` (`tournament_discovery_providers.dart:66`) já
/// observa, com o enriquecimento de nomes e fotos por cima. As seções do Focus
/// leem aquele provider; o Riverpod compartilha a assinatura entre elas, que é
/// o que a casca do portal precisou montar à mão com `acquireLive`.

/// A categoria em foco que o Focus escolhe sozinho (sem o seletor do
/// cabeçalho). Quem as seções observam é o [focusCategoryIdProvider].
///
/// Toda derivação de grupo depende dela: `poolId` só é único DENTRO da
/// categoria, e sem esse recorte o Grupo A do atleta vem fundido com o Grupo A
/// das outras categorias. A nav também depende: é o `bracketFormat` DESTA
/// categoria que decide se a terceira aba é `GRUPO` ou `CHAVE`.
///
/// A escolha em si mora em [resolveFocusCategoryId], pura e testável. Aqui só
/// entram as famílias que a casca e as seções JÁ observam — o Riverpod
/// compartilha a assinatura, então isto não abre listener novo no Firestore
/// (vale a mesma NOTA do topo do arquivo).
final focusAutoCategoryIdProvider =
    Provider.family<String?, String>((ref, tournamentId) {
  final next = ref.watch(athleteNextMatchProvider).valueOrNull;
  final fromNext =
      next != null && next.tournamentId == tournamentId ? next.match : null;

  // Atalho do dia de jogo. Sai ANTES de tocar nas partidas porque este provider
  // é reavaliado a cada emissão de `tournamentMatchCardsProvider` — ou seja, a
  // cada ponto marcado no torneio — e recortar/ordenar a lista inteira nessa
  // frequência seria trabalho jogado fora. (Quem depende daqui não reconstrói
  // por isso: `Provider` só notifica quando o VALOR muda, e o valor é um
  // `String?`.)
  final direct = fromNext?.categoryId.trim() ?? '';
  if (direct.isNotEmpty) return direct;

  final cards =
      ref.watch(tournamentMatchCardsProvider(tournamentId)).valueOrNull ??
          const [];
  final teamIdsByCategory = ref
          .watch(tournamentUserTeamIdsByCategoryProvider(tournamentId))
          .valueOrNull ??
      const <String, String>{};
  final offers = ref
          .watch(tournamentDetailProvider(tournamentId))
          .valueOrNull
          ?.categoryOffers ??
      const [];

  // A ordem das ofertas é a ordem em que o atleta vê as categorias no torneio;
  // o `where` mantém só aquelas em que ele está inscrito.
  final registered = teamIdsByCategory.keys.map((k) => k.trim()).toSet();
  final inOfferOrder = [
    for (final offer in offers)
      if (registered.contains(offer.id.trim())) offer.id.trim(),
  ];

  return resolveFocusCategoryId(
    nextMatchCategoryId: null,
    matches: [for (final c in cards) c.match],
    athleteTeamIds: athleteTeamIdsForHighlight(teamIdsByCategory),
    registeredCategoryIdsInOfferOrder: inOfferOrder,
  );
});

/// Categoria escolhida pelo atleta no seletor do cabeçalho do Focus; `null`
/// deixa o Focus decidir ([focusAutoCategoryIdProvider]). Vive só enquanto o
/// app está aberto: na próxima abertura volta a valer a da próxima partida.
final focusCategoryChoiceProvider =
    StateProvider.family<String?, String>((ref, tournamentId) => null);

/// As categorias em que o atleta está inscrito neste torneio, na ordem em que
/// o torneio as publica. O seletor do cabeçalho só aparece com duas ou mais.
final focusRegisteredCategoriesProvider =
    Provider.family<List<TournamentCategoryOffer>, String>((ref, tournamentId) {
  final teamIdsByCategory = ref
          .watch(tournamentUserTeamIdsByCategoryProvider(tournamentId))
          .valueOrNull ??
      const <String, String>{};
  final registered = teamIdsByCategory.keys.map((k) => k.trim()).toSet();
  final offers = ref
          .watch(tournamentDetailProvider(tournamentId))
          .valueOrNull
          ?.categoryOffers ??
      const <TournamentCategoryOffer>[];
  return [
    for (final offer in offers)
      if (registered.contains(offer.id.trim())) offer,
  ];
});

/// A categoria em foco: a que o atleta escolheu no seletor, se ainda for dele,
/// ou a automática. É ESTE que as seções e a casca observam.
final focusCategoryIdProvider =
    Provider.family<String?, String>((ref, tournamentId) {
  final chosen = ref.watch(focusCategoryChoiceProvider(tournamentId));
  final automatic = ref.watch(focusAutoCategoryIdProvider(tournamentId));
  if (chosen == null) return automatic;
  return resolveFocusCategoryChoice(
    chosen: chosen,
    automatic: automatic,
    registered: [
      for (final offer in ref.watch(focusRegisteredCategoriesProvider(tournamentId)))
        offer.id,
    ],
  );
});

/// Chamada de quadra já reconhecida pelo atleta ("Ok, estou indo").
///
/// Mora aqui, e não no estado do widget da seção, porque precisa sobreviver à
/// troca de seção dentro da casca — trocar para Chave e voltar não pode fazer
/// o alerta vermelho reaparecer.
///
/// Só local: não existe callable para avisar a mesa que o atleta viu a chamada.
class FocusAcknowledgedCall extends Notifier<String?> {
  @override
  String? build() => null;

  void acknowledge(String matchId) {
    final id = matchId.trim();
    if (id.isEmpty) return;
    state = id;
  }
}

final focusAcknowledgedCallProvider =
    NotifierProvider<FocusAcknowledgedCall, String?>(FocusAcknowledgedCall.new);

/// Backdrop "eliminada" no Agora — true quando a campanha acabou sem caminho e
/// não há próxima partida. A casca troca a foto full-bleed sem duplicar a UI.
final focusAgoraEliminatedProvider =
    Provider.family<bool, String>((ref, tournamentId) {
  final cards =
      ref.watch(tournamentMatchCardsProvider(tournamentId)).valueOrNull;
  if (cards == null) return false;

  final categoryId = ref.watch(focusCategoryIdProvider(tournamentId));
  if (categoryId == null || categoryId.isEmpty) return false;

  final teamIdsByCategory = ref
          .watch(tournamentUserTeamIdsByCategoryProvider(tournamentId))
          .valueOrNull ??
      const <String, String>{};
  final athleteTeamIds = athleteTeamIdsForHighlight(teamIdsByCategory);
  if (athleteTeamIds.isEmpty) return false;

  final all = [for (final c in cards) c.match];

  final detail = ref.watch(tournamentDetailProvider(tournamentId)).valueOrNull;
  var isDouble = false;
  var qualifiers = 2;
  var overallQualifiers = 0;
  var extraQualifiers = 0;
  KobCategoryState? kob;
  if (detail != null) {
    for (final o in detail.categoryOffers) {
      if (o.id == categoryId) {
        isDouble = isDoubleEliminationBracketFormat(o.bracketFormat);
        qualifiers = o.qualifiersPerGroup;
        overallQualifiers = o.overallQualifiers;
        extraQualifiers = o.extraQualifiers;
        kob = o.kob;
        break;
      }
    }
  }

  final categoryMatches =
      all.where((m) => m.categoryId == categoryId).toList();
  return athleteFocusCampaignEnded(
    matches: categoryMatches,
    categoryId: categoryId,
    myTeamIds: athleteTeamIds,
    isDoubleElimination: isDouble,
    qualifiersPerGroup: qualifiers,
    overallQualifiers: overallQualifiers,
    extraQualifiers: extraQualifiers,
    kob: kob,
  );
});

