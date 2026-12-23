import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/league_document_mapper.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

void main() {
  test('liga em escada: o ranking e a situação de cada rodada', () {
    final league = LeagueDocumentMapper.fromMap('esc', {
      'name': 'Liga Padel',
      'format': 'ladder',
      'ladderId': 'esc',
      'acceptsNewcomers': true,
      'stages': [
        {'id': 'round-1', 'name': 'Rodada 1', 'order': 1, 'state': 'done'},
        {'id': 'round-2', 'name': 'Rodada 2', 'order': 2, 'state': 'current'},
      ],
    });
    expect(league.ladderId, 'esc');
    expect(league.isLadder, isTrue);
    expect(league.acceptsNewcomers, isTrue);
    expect(league.stages.map((s) => s.state), [
      LeagueStageState.done,
      LeagueStageState.current,
    ]);
    expect(LeagueDocumentMapper.fromMap('c', {'name': 'C'}).isLadder, isFalse);
  });

  test('etapa da Grande Final chega marcada; sem o campo, etapa comum', () {
    final league = LeagueDocumentMapper.fromMap('l', {
      'name': 'Circuito',
      'stages': [
        {'id': 's1', 'name': 'Etapa 1', 'order': 1},
        {'id': 's2', 'name': 'Etapa 2', 'order': 2, 'isGrandFinal': false},
        {
          'id': 'grand-final',
          'name': 'Grande Final',
          'order': 3,
          'isGrandFinal': true,
        },
      ],
    });

    expect(league.stages.map((s) => s.isGrandFinal), [false, false, true]);
  });

  test('maps categoryName as canonical label and id fallback', () {
    final league = LeagueDocumentMapper.fromMap('liga-1', {
      'name': 'Circuito Teste',
      'categories': [
        {'categoryName': 'Misto C', 'id': 'cat-misto', 'genderType': 'mixed'},
        {'name': 'Feminino B'},
      ],
    });

    expect(league.categories, hasLength(2));
    expect(league.categories[0].id, 'cat-misto');
    expect(league.categories[0].name, 'Misto C');
    expect(league.categories[0].genderType, 'mixed');
    expect(league.categories[1].id, 'Feminino B');
    expect(league.categories[1].name, 'Feminino B');
    expect(league.categories[1].genderType, 'female');
  });

  test('maps extended league fields from Firestore', () {
    final league = LeagueDocumentMapper.fromMap('liga-2', {
      'name': 'nexaGO League',
      'organizationName': 'Associação Goiana de Beach Tennis',
      'description': 'Regulamento resumido.',
      'city': 'Aparecida de Goiânia',
      'state': 'GO',
      'plannedStagesCount': 6,
      'grandFinalEnabled': true,
      'grandFinalSpots': 16,
      'countingStagesMode': 'all_stages',
      'seasonStartAt': DateTime(2026, 6, 1),
      'seasonEndAt': DateTime(2026, 12, 15),
      'listingStatus': 'open',
      'stages': [],
    });

    expect(league.organizationName, 'Associação Goiana de Beach Tennis');
    expect(league.description, 'Regulamento resumido.');
    expect(league.state, 'GO');
    expect(league.plannedStagesCount, 6);
    expect(league.grandFinalEnabled, isTrue);
    expect(league.grandFinalSpots, 16);
    expect(league.totalStagesCount, 6);
    expect(league.countingStagesMode, LeaguePointsCountingMode.allStages);
  });

  test('o esporte da liga chega no modelo, pra capa padrão', () {
    // A liga grava `sport` com o MESMO vocabulário do torneio
    // (`league_create_mapper.dart`), então a capa padrão sai direto do doc —
    // não precisa inferir nada das etapas.
    final league = LeagueDocumentMapper.fromMap('liga-1', {
      'name': 'Liga nexaGO',
      'sport': 'beachVolleyball',
    });

    expect(league.sport, 'beachVolleyball');
  });

  test('liga sem esporte fica com string vazia, não nulo', () {
    final league = LeagueDocumentMapper.fromMap('liga-legado', {
      'name': 'Antiga',
    });

    expect(league.sport, '');
  });

  test('o dono da liga chega no modelo; sem o campo, nulo', () {
    final league = LeagueDocumentMapper.fromMap('liga-1', {
      'name': 'Liga nexaGO',
      'managerId': ' org-1 ',
    });

    expect(league.managerId, 'org-1');
    expect(LeagueDocumentMapper.fromMap('c', {'name': 'C'}).managerId, isNull);
  });
}
