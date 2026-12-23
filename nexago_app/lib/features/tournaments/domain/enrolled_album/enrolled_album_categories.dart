/// Uma categoria do Álbum: junta situação, blocos, vagas e textos.
library;

import '../../../../core/deep_link/app_domains.dart';
import '../tournament_detail_logic.dart' show categoryAcceptsWaitlist;
import '../tournament_discovery_models.dart';
import '../tournament_enrolled_athletes_logic.dart';
import '../tournament_poster_categories.dart';
import '../tournament_poster_context.dart';
import '../tournament_poster_models.dart';
import 'enrolled_album_situation.dart';
import 'enrolled_album_spots.dart';
import 'enrolled_album_tiles.dart';
import 'enrolled_album_view.dart';
import 'enrolled_album_words.dart';

/// A categoria pronta e o lugar dela na ordem de quem olha.
typedef RankedAlbumCategory = ({EnrolledAlbumCategory category, int rank});

/// [id] é o que a tela usa e só difere de `offer.id` quando este se repete no
/// torneio; a ação leva sempre o real.
RankedAlbumCategory buildAlbumCategory(
  PosterContext context, {
  required String id,
  required TournamentCategoryOffer offer,
  required List<TournamentEnrolledTeam> teams,
  required String viewerUid,
}) {
  final facts = _CategoryFacts(
    context,
    offer: offer,
    teams: teams,
    viewerUid: viewerUid,
    isRepeated: id != offer.id,
  );
  return (rank: facts.situation.rank, category: _categoryOf(facts, id: id));
}

EnrolledAlbumCategory _categoryOf(_CategoryFacts facts, {required String id}) {
  final _CategoryFacts(:words, :tiles, :occupancy, :action, :rail) = facts;
  final hasTotal = occupancy.total > 0;
  return EnrolledAlbumCategory(
    id: id,
    name: facts.offer.name,
    teamSize: words.teamSize,
    unitLabel: words.unitLabel,
    countLine: hasTotal
        ? words.countOfTotal(tiles.length, occupancy.total)
        : words.countOf(tiles.length),
    sheetCounter: hasTotal
        ? '${tiles.length} de ${occupancy.total}'
        : '${tiles.length}',
    spotsLine: facts.spotsLine,
    spotsTone: facts.spotsTone,
    railStatus: rail.text,
    railTone: rail.tone,
    group: facts.situation.group,
    canEnter:
        facts.context.isAthleteKnown &&
        action?.kind == EnrolledAlbumActionKind.register,
    tiles: tiles,
    slots: buildAlbumSlots(
      occupancy,
      words: words,
      tap: facts.tap,
      isOpen: facts.isOpen,
    ),
    people: words.isIndividual ? const [] : buildAlbumPeople(tiles),
    action: action,
    blockedLine: albumBlockedLineOf(
      facts.situation,
      context: facts.context,
      profileBlock: facts.profileBlock,
    ),
    inviteMessage: facts.canInvite
        ? _inviteMessage(facts.context, facts.offer)
        : null,
  );
}

/// As leituras de que mais de um texto da categoria depende.
class _CategoryFacts {
  _CategoryFacts(
    this.context, {
    required this.offer,
    required this.teams,
    required this.viewerUid,
    required this.isRepeated,
  });

  final PosterContext context;
  final TournamentCategoryOffer offer;
  final List<TournamentEnrolledTeam> teams;
  final String viewerUid;

  /// Outra oferta antes desta tem o mesmo id e ficou com as inscrições.
  final bool isRepeated;

  late final EnrolledAlbumWords words = EnrolledAlbumWords.of(offer);
  late final PosterCategory poster = buildPosterCategoryOf(context, offer);
  late final List<EnrolledAlbumTile> tiles = buildAlbumTiles(
    teams,
    words: words,
    viewerUid: viewerUid,
  );
  late final EnrolledAlbumSituation situation = albumSituationOf(
    context,
    offer: offer,
    poster: poster,
    hasMyTile: tiles.any((tile) => tile.isMine),
  );
  late final bool isOpen = isAlbumRegistrationOpen(context, offer);

  late final AlbumOccupancy occupancy = AlbumOccupancy(
    confirmed: tiles.length,
    total: poster.total,
    occupied: _knowsSpots ? poster.enrolled : null,
  );

  /// Com o id repetido a contagem é das duas juntas, e não dá para separar.
  bool get _knowsSpots =>
      !isRepeated &&
      context.input.enrollmentCountsResolved &&
      hasAlbumSpotsToShow(context, offer);

  late final String? spotsLine = occupancy.spotsLine(
    acceptsQueue: isOpen && categoryAcceptsWaitlist(offer),
  );
  late final EnrolledAlbumTone spotsTone = occupancy.toneWhen(isOpen: isOpen);
  late final AlbumProfileBlock? profileBlock = albumProfileBlockOf(
    context,
    offer,
    words,
  );
  late final EnrolledAlbumAction? action = albumActionOf(
    situation,
    context: context,
    words: words,
    categoryId: offer.id,
  );
  late final EnrolledAlbumSlotTap tap = _slotTapOf(
    situation,
    action: action,
    isOpen: isOpen,
  );

  bool get canInvite =>
      tap == EnrolledAlbumSlotTap.invite && (occupancy.free ?? 0) > 0;

  late final _Status rail = _railOf(
    situation,
    words: words,
    block: profileBlock,
    hasSpotPass: poster.standing == PosterCategoryStanding.spotPass,
    spots: (text: spotsLine ?? words.countOf(tiles.length), tone: spotsTone),
    count: words.countOf(tiles.length),
  );
}

/// Inscrições cuja categoria não existe (mais) no torneio: só leitura.
RankedAlbumCategory buildUnlistedAlbumCategory(
  PosterContext context, {
  required String id,
  required List<TournamentEnrolledTeam> teams,
  required String viewerUid,
}) {
  final words = EnrolledAlbumWords.forSize(
    teams.map((team) => team.members.length).reduce((a, b) => a > b ? a : b),
  );
  final tiles = buildAlbumTiles(teams, words: words, viewerUid: viewerUid);
  final situation = tiles.any((tile) => tile.isMine)
      ? EnrolledAlbumSituation.confirmed
      : EnrolledAlbumSituation.unlisted;
  final count = words.countOf(tiles.length);
  return (
    rank: situation.rank,
    category: EnrolledAlbumCategory(
      id: id,
      name: teams.first.categoryName,
      teamSize: words.teamSize,
      unitLabel: words.unitLabel,
      countLine: count,
      sheetCounter: '${tiles.length}',
      railStatus: situation.isMine ? words.mineLabel : count,
      group: situation.group,
      tiles: tiles,
      people: words.isIndividual ? const [] : buildAlbumPeople(tiles),
      action: albumActionOf(
        situation,
        context: context,
        words: words,
        categoryId: id,
      ),
    ),
  );
}

typedef _Status = ({String text, EnrolledAlbumTone tone});

/// Segunda linha do trilho e da folha. Com o torneio inteiro fechado a vaga
/// deixa de importar e fica quantos estão dentro ([count]).
_Status _railOf(
  EnrolledAlbumSituation situation, {
  required EnrolledAlbumWords words,
  required AlbumProfileBlock? block,
  required bool hasSpotPass,
  required _Status spots,
  required String count,
}) {
  _Status muted(String text) => (text: text, tone: EnrolledAlbumTone.muted);
  return switch (situation) {
    EnrolledAlbumSituation.confirmed => muted(words.mineLabel),
    EnrolledAlbumSituation.waitlisted => muted('Na fila de espera'),
    EnrolledAlbumSituation.incomplete => (
      text: 'Inscrição incompleta',
      tone: EnrolledAlbumTone.warning,
    ),
    EnrolledAlbumSituation.open when hasSpotPass => muted(
      'Vaga liberada para você',
    ),
    EnrolledAlbumSituation.open ||
    EnrolledAlbumSituation.queue ||
    EnrolledAlbumSituation.soldOut => spots,
    EnrolledAlbumSituation.blocked => muted(block?.label ?? count),
    EnrolledAlbumSituation.openingSoon => muted('Em breve'),
    EnrolledAlbumSituation.categoryClosed => muted('Encerrada'),
    EnrolledAlbumSituation.closed ||
    EnrolledAlbumSituation.started ||
    EnrolledAlbumSituation.finished ||
    EnrolledAlbumSituation.cancelled ||
    EnrolledAlbumSituation.unlisted => muted(count),
  };
}

EnrolledAlbumSlotTap _slotTapOf(
  EnrolledAlbumSituation situation, {
  required EnrolledAlbumAction? action,
  required bool isOpen,
}) {
  if (!isOpen) return EnrolledAlbumSlotTap.none;
  if (situation == EnrolledAlbumSituation.confirmed) {
    return EnrolledAlbumSlotTap.invite;
  }
  return action?.kind == EnrolledAlbumActionKind.register
      ? EnrolledAlbumSlotTap.action
      : EnrolledAlbumSlotTap.none;
}

/// `nexaShareText` acrescenta a hashtag da campanha.
String _inviteMessage(PosterContext context, TournamentCategoryOffer offer) {
  final tournament = context.tournament;
  return 'Ainda tem vaga em ${offer.name}, no torneio ${tournament.name}. '
      'Bora jogar? ${AppShareLinks.tournament(tournament.id)}';
}
