/// Os blocos da grade e as pessoas do Álbum.
library;

import '../discovery_spotlight_format.dart' show blankToNull;
import '../discovery_spotlight_tournament.dart' show joinWithAnd;
import '../tournament_enrolled_athletes_logic.dart';
import 'enrolled_album_view.dart';
import 'enrolled_album_words.dart';

const String _viewerName = 'Você';

bool isAlbumTeamOf(TournamentEnrolledTeam team, String viewerUid) =>
    viewerUid.isNotEmpty &&
    team.members.any((member) => member.uid == viewerUid);

/// A inscrição de quem olha primeiro, depois pelo que o bloco mostra.
List<EnrolledAlbumTile> buildAlbumTiles(
  List<TournamentEnrolledTeam> teams, {
  required EnrolledAlbumWords words,
  required String viewerUid,
}) {
  final tiles = [
    for (final team in teams) _tileOf(team, words: words, viewerUid: viewerUid),
  ];
  return _viewerFirst(
    tiles,
    isViewer: (tile) => tile.isMine,
    sortText: (tile) => tile.titleLines.join(' '),
  );
}

EnrolledAlbumTile _tileOf(
  TournamentEnrolledTeam team, {
  required EnrolledAlbumWords words,
  required String viewerUid,
}) {
  final members = [
    for (final member in team.members)
      buildAlbumPerson(member, viewerUid: viewerUid),
  ];
  final isMine = isAlbumTeamOf(team, viewerUid);
  final mineLabel = isMine ? words.mineLabel : null;
  if (words.isIndividual) return _soloTile(team, members, mineLabel);

  final names = [for (final member in members) member.fullName];
  final ownName = team.ownName;
  final firstNames = joinWithAnd([
    for (final name in names) name.split(' ').first,
  ]);
  return EnrolledAlbumTile(
    registrationId: team.registrationId,
    teamId: team.teamId,
    titleLines: ownName != null
        ? [ownName]
        : (words.teamSize == 2 ? names : [firstNames]),
    rosterLines: ownName == null
        ? const []
        : (words.teamSize == 2 ? names : [joinWithAnd(names)]),
    openTitle:
        ownName ??
        mineLabel ??
        (names.every((name) => name == kUnnamedEnrolledAthlete)
            ? _capitalized(words.singular)
            : firstNames),
    members: members,
    isMine: isMine,
    mineLabel: mineLabel,
    profileLabel: team.teamId.isEmpty ? null : words.teamProfileLabel,
    semanticLabel: _spokenTeam([?mineLabel, ?ownName], names),
  );
}

EnrolledAlbumTile _soloTile(
  TournamentEnrolledTeam team,
  List<EnrolledAlbumPerson> members,
  String? mineLabel,
) {
  final names = joinWithAnd([for (final member in members) member.fullName]);
  final athlete = members.first;
  return EnrolledAlbumTile(
    registrationId: team.registrationId,
    teamId: team.teamId,
    titleLines: [names],
    rosterLines: [?athlete.levelLabel, ?athlete.city],
    openTitle: names,
    members: members,
    isMine: mineLabel != null,
    mineLabel: mineLabel,
    isExpandable: false,
    semanticLabel: athlete.semanticLabel,
  );
}

/// "Sua equipe, Rede Furada: Bia Rocha e Lu Prado".
String _spokenTeam(List<String> labels, List<String> names) =>
    [if (labels.isNotEmpty) labels.join(', '), joinWithAnd(names)].join(': ');

String _capitalized(String word) => word[0].toUpperCase() + word.substring(1);

// ── Pessoas ─────────────────────────────────────────────────────────────────

EnrolledAlbumPerson buildAlbumPerson(
  TournamentEnrolledTeamMember member, {
  required String viewerUid,
  String? whereLine,
}) {
  final fullName = blankToNull(member.fullName);
  final isViewer = viewerUid.isNotEmpty && member.uid == viewerUid;
  final spokenName = isViewer
      ? 'Seu perfil'
      : (fullName == null ? 'Perfil de atleta' : 'Perfil de $fullName');
  return EnrolledAlbumPerson(
    uid: member.uid,
    name: isViewer ? _viewerName : fullName ?? kUnnamedEnrolledAthlete,
    fullName: fullName ?? kUnnamedEnrolledAthlete,
    initials: member.initials,
    photoUrl: member.photoUrl,
    levelLabel: member.levelLabel,
    city: member.city,
    isViewer: isViewer,
    whereLine: whereLine,
    semanticLabel: [
      spokenName,
      ?member.levelLabel,
      ?member.city,
      ?whereLine,
    ].join(', '),
  );
}

/// Visão "Atletas" de uma categoria.
List<EnrolledAlbumPerson> buildAlbumPeople(List<EnrolledAlbumTile> tiles) =>
    _peopleInOrder(
      {
        for (final tile in tiles)
          for (final person in tile.members) person.uid: person,
      }.values,
    );

/// Todo mundo do torneio, uma vez cada, com a categoria em que joga.
List<EnrolledAlbumPerson> buildAlbumEveryone(
  Iterable<({String categoryName, List<TournamentEnrolledTeam> teams})>
  categories, {
  required String viewerUid,
}) {
  final members = <String, TournamentEnrolledTeamMember>{};
  final where = <String, List<String>>{};
  for (final (:categoryName, :teams) in categories) {
    final inCategory = {
      for (final team in teams)
        for (final member in team.members) member.uid: member,
    };
    for (final MapEntry(key: uid, value: member) in inCategory.entries) {
      members[uid] = member;
      where[uid] = [...?where[uid], categoryName];
    }
  }
  return _peopleInOrder([
    for (final MapEntry(key: uid, value: member) in members.entries)
      buildAlbumPerson(
        member,
        viewerUid: viewerUid,
        whereLine: _whereLine(where[uid] ?? const []),
      ),
  ]);
}

String? _whereLine(List<String> names) =>
    names.length > 1 ? 'Em ${names.length} categorias' : names.firstOrNull;

/// Quem ainda não tem nome fica no fim: "Atleta" no meio do alfabeto pareceria
/// o nome de alguém.
List<EnrolledAlbumPerson> _peopleInOrder(Iterable<EnrolledAlbumPerson> people) {
  bool isNamed(EnrolledAlbumPerson person) =>
      person.isViewer || person.fullName != kUnnamedEnrolledAthlete;
  return [
    ..._viewerFirst(
      people.where(isNamed),
      isViewer: (person) => person.isViewer,
      sortText: (person) => person.fullName,
    ),
    ...people.where((person) => !isNamed(person)),
  ];
}

List<T> _viewerFirst<T>(
  Iterable<T> items, {
  required bool Function(T) isViewer,
  required String Function(T) sortText,
}) {
  final keyed = [
    for (final (index, item) in items.indexed)
      (
        item: item,
        rank: isViewer(item) ? 0 : 1,
        text: foldAlbumText(sortText(item)),
        index: index,
      ),
  ];
  keyed.sort((a, b) {
    if (a.rank != b.rank) return a.rank - b.rank;
    final byText = a.text.compareTo(b.text);
    return byText != 0 ? byText : a.index - b.index;
  });
  return [for (final entry in keyed) entry.item];
}
