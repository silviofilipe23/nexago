/// Decide tudo o que a tela "Equipes inscritas" (visual Álbum) mostra.
///
/// Função pura, com o relógio por parâmetro. Cada peça mora num arquivo irmão
/// `enrolled_album_*.dart`; aqui fica só a montagem.
library;

import '../../../../core/time/nexago_event_timezone.dart';
import '../tournament_discovery_labels.dart' show tournamentShortMonth;
import '../tournament_discovery_models.dart';
import '../tournament_enrolled_athletes_logic.dart';
import '../tournament_poster_context.dart';
import '../tournament_poster_models.dart';
import 'enrolled_album_categories.dart';
import 'enrolled_album_situation.dart';
import 'enrolled_album_tiles.dart';
import 'enrolled_album_view.dart';

const _groupTitles = <EnrolledAlbumGroup, String>{
  EnrolledAlbumGroup.mine: 'Você está dentro',
  EnrolledAlbumGroup.playable: 'Você pode jogar',
  EnrolledAlbumGroup.watching: 'Para acompanhar',
};

/// Tudo o que entra na decisão.
class EnrolledAlbumInput {
  const EnrolledAlbumInput({
    required this.poster,
    required this.teams,
    this.viewerUid = '',
  });

  /// A mesma entrada do detalhe do torneio: quem pode entrar em cada categoria
  /// é uma regra só no app. Traz também o relógio.
  final TournamentPosterInput poster;

  /// Inscrições confirmadas (`tournamentEnrolledTeamsProvider`).
  final List<TournamentEnrolledTeam> teams;

  /// Vazio para quem está deslogado.
  final String viewerUid;
}

EnrolledAlbumView buildEnrolledAlbumView(EnrolledAlbumInput input) {
  final context = PosterContext(input.poster);
  final tournament = context.tournament;
  final deadlineLine = _deadlineLine(context);
  if (!tournament.enrolledTeamsVisible) {
    return EnrolledAlbumView(
      tournamentName: tournament.name,
      deadlineLine: deadlineLine,
      categories: const [],
      initialCategoryId: '',
      isRosterHidden: true,
    );
  }
  final viewerUid = input.viewerUid.trim();
  final roster = _rosterByCategory(tournament.categoryOffers, input.teams);
  final categories = _categoriesInOrder(context, roster, viewerUid);
  return EnrolledAlbumView(
    tournamentName: tournament.name,
    deadlineLine: deadlineLine,
    categories: categories,
    initialCategoryId: _initialCategoryId(categories),
    groups: _groupsOf(categories),
    refreshAt: _refreshAt(context),
    everyone: buildAlbumEveryone([
      for (final (offer, teams) in roster.listed)
        (categoryName: offer.name, teams: teams),
      for (final teams in roster.unlisted.values)
        (categoryName: teams.first.categoryName, teams: teams),
    ], viewerUid: viewerUid),
  );
}

// ── Equipe ↔ categoria ──────────────────────────────────────────────────────

typedef _Roster = ({
  /// Na ordem do organizador, inclusive as sem ninguém.
  List<(TournamentCategoryOffer, List<TournamentEnrolledTeam>)> listed,

  /// Pelo `categoryId` que veio na inscrição.
  Map<String, List<TournamentEnrolledTeam>> unlisted,
});

_Roster _rosterByCategory(
  List<TournamentCategoryOffer> offers,
  List<TournamentEnrolledTeam> teams,
) {
  final byOffer = _groupBy(
    teams,
    (team) => _offerIndexOf(offers, team.categoryId),
  );
  return (
    listed: [
      for (final (index, offer) in offers.indexed)
        (offer, byOffer[index] ?? const []),
    ],
    unlisted: _groupBy(
      byOffer[-1] ?? const [],
      (team) => team.categoryId.trim(),
    ),
  );
}

/// Na ordem em que as chaves aparecem.
Map<K, List<T>> _groupBy<K, T>(Iterable<T> items, K Function(T) keyOf) {
  final groups = <K, List<T>>{};
  for (final item in items) {
    (groups[keyOf(item)] ??= []).add(item);
  }
  return groups;
}

/// Pelo id; senão pelo nome, que inscrição legada guarda no `categoryId`
/// (a mesma tolerância de `resolveInscriptionCountForOffer`). -1 = nenhuma.
int _offerIndexOf(List<TournamentCategoryOffer> offers, String categoryId) {
  final key = categoryId.trim().toLowerCase();
  final byId = offers.indexWhere((o) => o.id.trim().toLowerCase() == key);
  return byId >= 0
      ? byId
      : offers.indexWhere((o) => o.name.trim().toLowerCase() == key);
}

// ── Ordem, grupos e abertura ────────────────────────────────────────────────

List<EnrolledAlbumCategory> _categoriesInOrder(
  PosterContext context,
  _Roster roster,
  String viewerUid,
) {
  final ids = _uniqueIds([
    for (final (offer, _) in roster.listed) offer.id,
    ...roster.unlisted.keys,
  ]);
  final ranked = [
    for (final (index, (offer, teams)) in roster.listed.indexed)
      buildAlbumCategory(
        context,
        id: ids[index],
        offer: offer,
        teams: teams,
        viewerUid: viewerUid,
      ),
    for (final MapEntry(key: id, value: teams) in roster.unlisted.entries)
      buildUnlistedAlbumCategory(
        context,
        id: id,
        teams: teams,
        viewerUid: viewerUid,
      ),
  ];
  // Dentro de cada faixa vale a ordem do organizador.
  final ranks = {for (final entry in ranked) entry.rank}.toList()..sort();
  return [
    for (final rank in ranks)
      for (final entry in ranked)
        if (entry.rank == rank) entry.category,
  ];
}

/// Ofertas legadas sem id e com o mesmo nome chegam com o id repetido: da
/// segunda em diante ele ganha um sufixo ("Categoria#2"), na ordem do
/// organizador.
List<String> _uniqueIds(List<String> ids) {
  final taken = ids.toSet();
  final seen = <String>{};
  String unique(String id) {
    if (seen.add(id)) return id;
    var copy = 2;
    while (!taken.add('$id#$copy')) {
      copy++;
    }
    return '$id#$copy';
  }

  return [for (final id in ids) unique(id)];
}

String _initialCategoryId(List<EnrolledAlbumCategory> categories) {
  final mine = categories
      .where((category) => category.tiles.any((tile) => tile.isMine))
      .firstOrNull;
  return (mine ?? categories.firstOrNull)?.id ?? '';
}

List<EnrolledAlbumCategoryGroup> _groupsOf(
  List<EnrolledAlbumCategory> categories,
) {
  final byGroup = _groupBy(categories, (category) => category.group);
  return [
    for (final MapEntry(key: group, value: title) in _groupTitles.entries)
      if (byGroup[group] case final members?)
        EnrolledAlbumCategoryGroup(
          title: title,
          categoryIds: [for (final category in members) category.id],
        ),
  ];
}

// ── Prazo ───────────────────────────────────────────────────────────────────

/// A abertura ou o prazo, o que vier primeiro depois de agora.
DateTime? _refreshAt(PosterContext context) {
  final PosterContext(:tournament, :now) = context;
  final upcoming = [
    ?tournament.registrationOpensAt,
    ?tournament.registrationClosesAt,
  ].where((instant) => instant.isAfter(now)).toList()..sort();
  return upcoming.firstOrNull;
}

/// "Inscrições até 10 jan", no dia de São Paulo; nulo sem prazo declarado.
String? _deadlineLine(PosterContext context) {
  final closesAt = context.tournament.registrationClosesAt;
  if (closesAt == null) return null;
  final hasEnded =
      context.isOver || context.isDeadlineOver || isAlbumListingClosed(context);
  if (hasEnded) return 'Inscrições encerradas';
  final day = toNexagoEventLocal(closesAt);
  return 'Inscrições até ${day.day} ${tournamentShortMonth(day.month)}';
}
