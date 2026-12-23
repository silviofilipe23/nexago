/// A busca do Álbum: por nome de atleta e nome de equipe.
library;

import '../discovery_spotlight_format.dart' show blankToNull;
import '../tournament_enrolled_athletes_logic.dart'
    show kUnnamedEnrolledAthlete;
import 'enrolled_album_view.dart';
import 'enrolled_album_words.dart';

/// Segunda linha de "nada encontrado": por que alguém pode não aparecer.
const String _emptyHelp =
    'Aqui só aparece quem já tem a inscrição confirmada. '
    'Tente outra parte do nome.';

/// Sem acento e sem caixa; todas as palavras de [query] precisam bater. Numa
/// inscrição elas podem estar em pessoas diferentes ("dani carol").
EnrolledAlbumSearchResult searchEnrolledAlbum(
  EnrolledAlbumView view,
  String query,
) {
  final text = blankToNull(query);
  if (text == null) {
    return EnrolledAlbumSearchResult(
      query: '',
      peopleTitle: 'Todos os atletas',
      people: view.everyone,
    );
  }
  final words = foldAlbumText(
    text,
  ).split(' ').where((word) => word.isNotEmpty).toList(growable: false);
  final people = [
    for (final person in view.everyone)
      if (_hasAll(_nameOf(person), words)) person,
  ];
  final entries = [
    for (final category in view.categories)
      for (final tile in category.tiles)
        if (_hasAll(_searchableText(tile), words))
          _entryOf(category, tile, words),
  ];
  return EnrolledAlbumSearchResult(
    query: text,
    peopleTitle: 'Atletas',
    people: people,
    entries: entries,
    emptyLine: people.isEmpty && entries.isEmpty
        ? 'Nada com “$text”\n$_emptyHelp'
        : null,
  );
}

/// Só pontuação não procura nada, e por isso não acha nada.
bool _hasAll(String text, List<String> words) =>
    words.isNotEmpty && words.every(foldAlbumText(text).contains);

/// Vazio para quem não tem perfil: "Atleta" não é nome.
String _nameOf(EnrolledAlbumPerson person) =>
    person.fullName == kUnnamedEnrolledAthlete ? '' : person.fullName;

/// O nome próprio da equipe: é quando o bloco mostra o elenco à parte.
String? _ownNameOf(EnrolledAlbumTile tile) =>
    tile.isExpandable && tile.rosterLines.isNotEmpty
    ? tile.titleLines.first
    : null;

String _searchableText(EnrolledAlbumTile tile) =>
    [?_ownNameOf(tile), ...tile.members.map(_nameOf)].join(' ');

/// Um atleta por linha, também na equipe de três ou mais: só assim o destaque
/// aponta a pessoa.
EnrolledAlbumSearchEntry _entryOf(
  EnrolledAlbumCategory category,
  EnrolledAlbumTile tile,
  List<String> words,
) {
  bool isHit(String text) => words.any(foldAlbumText(text).contains);
  final ownName = _ownNameOf(tile);
  final athletes = [
    for (final person in tile.members)
      EnrolledAlbumSearchLine(person.fullName, isHit: isHit(_nameOf(person))),
  ];
  return EnrolledAlbumSearchEntry(
    categoryId: category.id,
    categoryName: category.name,
    tile: tile,
    titleLines: ownName == null
        ? athletes
        : [EnrolledAlbumSearchLine(ownName, isHit: isHit(ownName))],
    rosterLines: ownName != null
        ? athletes
        : [
            for (final line
                in tile.isExpandable ? const <String>[] : tile.rosterLines)
              EnrolledAlbumSearchLine(line),
          ],
  );
}
