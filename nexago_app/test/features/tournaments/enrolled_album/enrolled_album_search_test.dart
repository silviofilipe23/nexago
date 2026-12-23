import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_logic.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_search.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';

import 'enrolled_album_fixtures.dart';

List<String> _names(EnrolledAlbumSearchResult result) => [
  for (final person in result.people) person.fullName,
];

Map<String, bool> _hits(List<EnrolledAlbumSearchLine> lines) => {
  for (final line in lines) line.text: line.isHit,
};

void main() {
  final view = albumFixtureView();

  test('vazia: todo mundo, sem inscrições nem aviso', () {
    final result = searchEnrolledAlbum(view, '   ');

    expect(result.query, isEmpty);
    expect(result.peopleTitle, 'Todos os atletas');
    expect(result.people, view.everyone);
    expect(result.entries, isEmpty);
    expect(result.emptyLine, isNull);
  });

  test('uma palavra: a atleta e as inscrições dela em 3 categorias', () {
    final result = searchEnrolledAlbum(view, ' nina ');

    expect(result.query, 'nina');
    expect(result.peopleTitle, 'Atletas');
    expect(_names(result), ['Nina Costa']);
    expect(result.people.single.whereLine, 'Em 3 categorias');
    expect(result.entries.map((e) => e.categoryName), [
      'Feminino Iniciante',
      'Quarteto Misto 4x4',
      'Rainha da Praia',
    ]);
    expect(result.emptyLine, isNull);
  });

  test('só a linha que bate fica em destaque', () {
    final entries = searchEnrolledAlbum(view, 'nina').entries;

    expect(_hits(entries[0].titleLines), {
      'Tati Melo': false,
      'Nina Costa': true,
    });
    expect(_hits(entries[1].titleLines), {'Areia Movediça': false});
    expect(_hits(entries[1].rosterLines), {
      'Léo Antunes': false,
      'Dani Farias': false,
      'Igor Sales': false,
      'Nina Costa': true,
    });
    expect(_hits(entries[2].titleLines), {'Nina Costa': true});
    expect(_hits(entries[2].rosterLines), {
      'Iniciante 1': false,
      'Aparecida de Goiânia': false,
    });
  });

  test('duas palavras: todas precisam bater, em qualquer ordem', () {
    expect(_names(searchEnrolledAlbum(view, 'farias dani')), ['Dani Farias']);
    expect(_names(searchEnrolledAlbum(view, 'dani nunes')), isEmpty);
  });

  test('duas palavras de pessoas diferentes acham a inscrição', () {
    final result = searchEnrolledAlbum(view, 'dani carol');

    expect(result.people, isEmpty);
    expect(result.entries.single.categoryId, 'fem-ini');
    expect(result.emptyLine, isNull);
  });

  test('sem acento e sem caixa, dos dois lados', () {
    expect(_names(searchEnrolledAlbum(view, 'ERICA')), ['Érica Vaz']);
    expect(_names(searchEnrolledAlbum(view, 'érica')), ['Érica Vaz']);
  });

  test('nome de equipe', () {
    final result = searchEnrolledAlbum(view, 'movedica');

    expect(result.people, isEmpty);
    expect(result.entries.single.tile.openTitle, 'Areia Movediça');
    expect(_hits(result.entries.single.titleLines), {'Areia Movediça': true});
  });

  test('quem olha é achado pelo próprio nome', () {
    final result = searchEnrolledAlbum(view, 'bia');

    expect(result.people.single.name, 'Você');
    expect(_hits(result.entries.single.titleLines)['Bia Rocha'], isTrue);
  });

  test('nível e cidade não são busca', () {
    expect(searchEnrolledAlbum(view, 'trindade').entries, isEmpty);
  });

  test('nada encontrado', () {
    final result = searchEnrolledAlbum(view, 'zzz');

    expect(result.people, isEmpty);
    expect(result.entries, isEmpty);
    expect(result.emptyLine, startsWith('Nada com “zzz”\n'));
    expect(result.emptyLine, contains('inscrição confirmada'));
    expect(
      searchEnrolledAlbum(view, '??').emptyLine,
      startsWith('Nada com “??”\n'),
    );
  });

  test('atleta sem perfil não é achado por "atleta"', () {
    final missing = buildEnrolledAlbumView(
      albumFixtureInput(missingProfiles: {'Lu Prado', 'Caio Braga'}),
    );
    final result = searchEnrolledAlbum(missing, 'atleta');

    expect(result.people, isEmpty);
    expect(result.entries, isEmpty);
  });
}
