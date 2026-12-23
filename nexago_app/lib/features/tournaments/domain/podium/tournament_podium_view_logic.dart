import '../focus/campaign_story.dart';
import '../focus/campaign_story_builder.dart';
import '../kob/kob_category.dart';
import '../kob/kob_phases_view.dart';
import '../tournament_category_key.dart';
import '../tournament_detail_model.dart';
import '../tournament_discovery_models.dart';
import '../tournament_match.dart';
import '../tournament_match_card_view_model.dart';
import '../tournament_matches_logic.dart';
import '../tournament_podium_logic.dart';
import '../tournament_poster_format.dart' show posterMoney;
import 'podium_campaign.dart';
import 'podium_entrants.dart';
import 'podium_final_score.dart';
import 'podium_match_reading.dart';
import 'podium_story_matches.dart';
import 'podium_teams.dart';
import 'podium_viewer_standing.dart';
import 'podium_words.dart';
import 'tournament_podium_view.dart';

const _individualNote =
    'Formato individual: na final, cada finalista joga com um parceiro.';
const _kingOfCourtNote =
    'King of the Court: o pódio sai da tabela da rodada final.';

const _runnerUpPlace = 2;
const _fourthPlace = 4;

/// Monta a tela de pódio inteira a partir do que o detalhe do torneio já tem.
///
/// Os três mapas por categoria aceitam a chave legada (o nome no lugar do id).
/// [viewerUid] só serve para achar o rosto de quem está logado dentro do
/// elenco; [extraTeamsById] traz as equipes que não aparecem nos lados de
/// nenhuma partida (ver [podiumKingOfCourtTeamIds]).
PodiumScreenView buildPodiumScreenView({
  required TournamentDetail tournament,
  required List<TournamentMatchCardViewModel> cards,
  required Map<String, String> viewerTeamIdsByCategoryId,
  required Map<String, int> enrollmentCountByCategoryId,
  Map<String, PodiumAwardView> awardByCategoryId = const {},
  String viewerUid = '',
  Map<String, TournamentMatchCardTeamViewModel> extraTeamsById = const {},
}) {
  final offers = tournament.categoryOffers;
  final podiums = tournamentPodiumsByCategory(categories: offers, cards: cards);

  final builders = [
    for (final (i, offer) in offers.indexed)
      _CategoryBuilder(
        tournament: tournament,
        offer: offer,
        podium: podiums[i],
        cards: [
          for (final card in cards)
            if (_belongsTo(card.match.categoryId, offer, offers)) card,
        ],
        viewerTeamId: valueForCategory(
          byCategoryKey: viewerTeamIdsByCategoryId,
          offers: offers,
          categoryId: offer.id,
        ),
        enrolled: _enrolledIn(offer, offers, enrollmentCountByCategoryId),
        award: valueForCategory(
          byCategoryKey: awardByCategoryId,
          offers: offers,
          categoryId: offer.id,
        ),
        viewerUid: viewerUid,
        extraTeamsById: extraTeamsById,
      ),
  ];

  return PodiumScreenView(
    tournamentName: tournament.name.trim(),
    categories: [for (final builder in builders) builder.build()],
    initialCategoryId: _initialCategoryIdOf(builders),
  );
}

/// Equipes do King of the Court que a tela precisa nomear: quem subiu e a do
/// atleta logado. A rodada grava só o elenco, então os cards não trazem nome.
Set<String> podiumKingOfCourtTeamIds({
  required List<TournamentMatchCardViewModel> cards,
  Iterable<String> viewerTeamIds = const [],
}) {
  final rounds = [
    for (final card in cards)
      if (card.match.isKingOfCourt && card.match.isCompleted) card.match,
  ];
  return {
    for (final round in rounds)
      if (isPodiumFinal(round)) ...round.kocStandingTeamIds.take(3),
    for (final id in viewerTeamIds)
      if (rounds.any((m) => matchInvolvesTeam(m, id))) id.trim(),
  }..removeWhere((id) => id.trim().isEmpty);
}

bool _belongsTo(
  String categoryKey,
  TournamentCategoryOffer offer,
  List<TournamentCategoryOffer> offers,
) => identical(offerForCategoryKey(offers, categoryKey), offer);

/// Soma, e não a primeira que achar: a mesma categoria pode ter inscrições
/// gravadas com o id e outras, antigas, com o nome.
int _enrolledIn(
  TournamentCategoryOffer offer,
  List<TournamentCategoryOffer> offers,
  Map<String, int> counts,
) => [
  for (final MapEntry(:key, :value) in counts.entries)
    if (_belongsTo(key, offer, offers)) value,
].fold(0, (total, value) => total + value);

String _initialCategoryIdOf(List<_CategoryBuilder> builders) {
  _CategoryBuilder? best;
  var bestRank = 0;
  for (final builder in builders) {
    final rank = builder.viewer.rank;
    if (rank == null) continue;
    // Só troca se for melhor: no empate fica a primeira da ordem do torneio.
    if (best == null || rank < bestRank) {
      best = builder;
      bestRank = rank;
    }
  }
  final chosen =
      best ??
      builders.where((b) => b.podium.isDecided).firstOrNull ??
      builders.firstOrNull;
  return chosen?.offer.id ?? '';
}

class _CategoryBuilder {
  _CategoryBuilder({
    required this.tournament,
    required this.offer,
    required this.podium,
    required this.cards,
    required String? viewerTeamId,
    required this.enrolled,
    required this.award,
    required this.viewerUid,
    required this.extraTeamsById,
  }) : viewerTeamId = viewerTeamId?.trim() ?? '';

  final TournamentDetail tournament;
  final TournamentCategoryOffer offer;
  final TournamentCategoryPodium podium;
  final List<TournamentMatchCardViewModel> cards;
  final int enrolled;
  final PodiumAwardView? award;
  final String viewerUid;
  final Map<String, TournamentMatchCardTeamViewModel> extraTeamsById;
  final String viewerTeamId;

  late final PodiumWords words = PodiumWords(offer);
  late final List<TournamentMatch> matches = [for (final c in cards) c.match];

  /// Quantas disputam: as da chave. As inscrições só valem antes dela.
  late final int entrantCount = switch (entrantsOf(matches).length) {
    0 => enrolled,
    final count => count,
  };

  late final PodiumTeams teams = PodiumTeams.fromCards(
    cards,
    words: words,
    viewerUid: viewerUid,
    extraSides: extraTeamsById,
  );

  /// Se houver mais de uma, vale a última, como em [computeCategoryPodium].
  late final TournamentMatch? finalMatch = matches
      .where(isPodiumFinal)
      .lastOrNull;

  // ── Situação ─────────────────────────────────────────────────────────────

  late final List<String> finalistIds = _finalistIdsOf();

  List<String> _finalistIdsOf() {
    final match = finalMatch;
    if (podium.isDecided || match == null) return const [];
    if (match.isCompleted || match.isCanceled || match.isKingOfCourt) {
      return const [];
    }
    final ids = match.kob == null
        ? [match.teamAId.trim(), match.teamBId.trim()]
        : _kingOfBeachFinalists();
    return ids.length == 2 && ids.every((id) => id.isNotEmpty) ? ids : const [];
  }

  List<String> _kingOfBeachFinalists() =>
      buildKobPhasesView(
        state: offer.kob ?? const KobCategoryState(config: KobConfig.fallback),
        categoryMatches: matches,
      ).finalView?.finalists ??
      const [];

  PodiumCategoryStage get stage {
    if (podium.isDecided) return PodiumCategoryStage.decided;
    return finalistIds.isEmpty
        ? PodiumCategoryStage.open
        : PodiumCategoryStage.awaitingFinal;
  }

  late final PodiumViewerStanding viewer = PodiumViewerStanding(
    teamId: viewerTeamId,
    matches: matches,
    podium: podium,
    finalistIds: finalistIds,
  );

  // ── Montagem ─────────────────────────────────────────────────────────────

  PodiumCategoryView build() {
    final isDecided = podium.isDecided;
    final finalScore = isDecided
        ? buildPodiumFinalScore(finalMatch, teams)
        : null;
    final outsider = isDecided ? _outsiderOf() : null;
    final story = _storyOf();
    final pending = isDecided ? null : _pendingTexts();

    return PodiumCategoryView(
      categoryId: offer.id,
      categoryName: offer.name,
      stage: stage,
      railStatus: _railStatusOf(outsider),
      isViewerHighlighted: viewer.hasPlayed,
      isIndividual: words.isIndividual,
      steps: [
        for (final place in podium.places)
          _stepOf(place, hasFinalScore: finalScore != null),
      ],
      finalists: [for (final id in finalistIds) _finalistOf(id)],
      pendingTitle: pending?.title ?? '',
      pendingMessage: pending?.message ?? '',
      pendingPanelTitle: finalistIds.isEmpty ? '' : words.finalistsTitle,
      finalScore: finalScore,
      outsider: outsider,
      award: isDecided ? award : null,
      note: isDecided ? _noteOf() : null,
      viewerStory: story,
      action: _actionOf(story),
      initialPlace:
          viewer.place ??
          (viewer.isFourth && outsider?.campaign != null ? _fourthPlace : 1),
    );
  }

  PodiumStepView _stepOf(
    TournamentPodiumPlace place, {
    required bool hasFinalScore,
  }) {
    final isViewer = viewer.isMe(place.teamId);
    final team = teams.of(place.teamId, isViewer: isViewer);
    return PodiumStepView(
      place: place.place,
      teamId: place.teamId,
      nameLines: team.nameLines,
      athletes: team.athletes,
      isViewer: isViewer,
      panelTitle: isViewer
          ? words.viewerTitle(place.place)
          : words.title(place.place),
      panelSubtitle: _subtitleFor(team, place.place),
      prizeLabel: place.prizeValue > 0 ? posterMoney(place.prizeValue) : null,
      showsFinalScore: hasFinalScore && place.place <= _runnerUpPlace,
      campaign: _campaignOf(place.teamId),
      profileTeamId: team.profileTeamId,
      profileLabel: team.profileLabel,
      semanticLabel:
          '${place.place}º lugar, ${team.fullName}'
          '${isViewer ? ', seu degrau' : ''}',
    );
  }

  /// O nome da equipe quando ela tem um; senão "1º entre 12 duplas". Sem nada
  /// disso no 3º, os nomes: o título já disse "3º lugar".
  String _subtitleFor(PodiumTeam team, int place) {
    if (team.ownName case final name?) return name;
    final among = words.placeAmong(
      place,
      entrantCount,
      titleHasPlace: place > _runnerUpPlace,
    );
    return among.isEmpty ? team.fullName : among;
  }

  PodiumCampaignView? _campaignOf(String teamId) => buildPodiumCampaign(
    categoryMatches: matches,
    teamId: teamId,
    words: words,
  );

  PodiumFinalistView _finalistOf(String teamId) {
    final isViewer = viewer.isMe(teamId);
    final team = teams.of(teamId, isViewer: isViewer);
    return PodiumFinalistView(
      teamId: teamId,
      nameLines: team.nameLines,
      athletes: team.athletes,
      isViewer: isViewer,
      profileTeamId: team.profileTeamId,
      semanticLabel:
          'Na final: ${team.fullName}${isViewer ? ', você está na final' : ''}',
    );
  }

  PodiumOutsiderView? _outsiderOf() {
    if (viewer.place != null || viewer.played.isEmpty) return null;
    final team = teams.of(viewerTeamId, isViewer: true);
    final isFourth = viewer.isFourth;
    final subtitle = viewer.stoppedAt;
    return PodiumOutsiderView(
      placeLabel: isFourth ? '$_fourthPlaceº' : null,
      title: team.viewerTitle,
      subtitle: subtitle,
      athlete: team.viewerAthlete,
      panelTitle: isFourth ? words.viewerTitle(_fourthPlace) : 'Sua campanha',
      panelSubtitle:
          team.ownName ??
          (isFourth ? _subtitleFor(team, _fourthPlace) : subtitle),
      campaign: _campaignOf(viewerTeamId),
      semanticLabel: [
        if (isFourth) '$_fourthPlaceº lugar',
        '${team.viewerTitle}. $subtitle',
      ].join('. '),
    );
  }

  String _railStatusOf(PodiumOutsiderView? outsider) {
    if (viewer.place case final place?) return 'Você, $placeº lugar';
    if (viewer.isFinalist) return 'Você está na final';
    if (outsider != null) {
      if (viewer.isFourth) return 'Você, $_fourthPlaceº lugar';
      if (viewer.hasThirdPlacePending) return 'Você joga pelo 3º lugar';
      return 'Você ${_lowerFirst(outsider.subtitle)}';
    }
    if (podium.isDecided) return words.entriesLabel(entrantCount);
    if (finalMatch?.isCanceled ?? false) return 'Sem pódio';
    if (finalMatch?.isInProgress ?? false) return 'Final em quadra';
    return finalMatch?.isCompleted ?? true
        ? 'Sem pódio ainda'
        : 'Falta a final';
  }

  ({String title, String message}) _pendingTexts() {
    if (finalistIds.isNotEmpty) {
      return (
        title: finalMatch!.isInProgress
            ? 'A final está em quadra'
            : 'Falta jogar a final',
        message: 'O pódio sobe aqui quando o resultado sair.',
      );
    }
    return (title: 'O pódio ainda não saiu', message: _whatIsMissing());
  }

  String _whatIsMissing() {
    final match = finalMatch;
    if (matches.isEmpty) return 'A chave desta categoria ainda não tem jogos.';
    if (match?.isCanceled ?? false) return 'A final foi cancelada.';
    final allPlayed = matches.every((m) => m.isCompleted || m.isCanceled);
    if ((match?.isCompleted ?? false) || allPlayed) {
      return 'Falta confirmar o resultado.';
    }
    return matches.any((m) => m.isKingOfCourt)
        ? 'Falta jogar a rodada final.'
        : 'Falta definir quem joga a final.';
  }

  String? _noteOf() {
    if (offer.isKingOfBeach) return _individualNote;
    return (finalMatch?.isKingOfCourt ?? false) ? _kingOfCourtNote : null;
  }

  CampaignStoryData? _storyOf() {
    if (viewer.played.isEmpty || words.isIndividual) return null;
    return buildCampaignStory(
      tournament: tournament,
      offer: offer,
      categoryId: offer.id,
      categoryMatches: matchesUnderCategoryKey(matches, offer.id),
      myTeamIds: {viewerTeamId},
      nameOf: teams.rawNameOf,
      playersOf: teams.playersOf,
    );
  }

  /// Com a categoria em disputa a campanha ainda não acabou: o convite para
  /// compartilhar só aparece com o pódio decidido.
  PodiumActionView _actionOf(CampaignStoryData? story) {
    if (story == null || !podium.isDecided) {
      return const PodiumActionView(
        kind: PodiumActionKind.openBracket,
        label: 'Ver a chave da categoria',
      );
    }
    return viewer.place != null
        ? const PodiumActionView(
            kind: PodiumActionKind.sharePodium,
            label: 'Compartilhar meu pódio',
          )
        : const PodiumActionView(
            kind: PodiumActionKind.shareCampaign,
            label: 'Compartilhar minha campanha',
          );
  }
}

String _lowerFirst(String text) =>
    text.isEmpty ? text : text[0].toLowerCase() + text.substring(1);
