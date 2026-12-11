import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_document_mapper.dart';

/// Modo "melhores campanhas" do grupos + mata-mata — mesma ordem do servidor
/// (`resolveOverallQualifiers`) e dos portais: com a chave gerada
/// (`categoryOps[cat].bracketConfig` presente) vale SÓ o que ela guarda; campo
/// ausente ali = por grupo. Sem chave gerada, vale o da categoria.
void main() {
  Map<String, dynamic> torneio({
    Object? categoryOverall,
    Map<String, dynamic>? categoryOps,
  }) =>
      {
        'name': 'Copa Teste',
        'categories': [
          {
            'id': 'cat-1',
            'categoryName': 'Dupla Masculina',
            'bracketFormat': 'groups_knockout',
            'qualifiersPerGroup': 2,
            if (categoryOverall != null) 'overallQualifiers': categoryOverall,
          },
        ],
        if (categoryOps != null) 'categoryOps': categoryOps,
      };

  int overallOf(Map<String, dynamic> data) =>
      TournamentDocumentMapper.detailFromMap('t1', data)
          .categoryOffers
          .single
          .overallQualifiers;

  test('sem nada configurado: 0, classificação por grupo', () {
    expect(overallOf(torneio()), 0);
  });

  test('sem chave gerada: vale o da categoria', () {
    expect(overallOf(torneio(categoryOverall: 8)), 8);
  });

  test('chave gerada no modo novo: vale o do bracketConfig', () {
    final data = torneio(
      categoryOverall: 8,
      categoryOps: {
        'cat-1': {
          'bracketStatus': 'published',
          'bracketConfig': {'qualifiersPerGroup': 2, 'overallQualifiers': 16},
        },
      },
    );

    expect(overallOf(data), 16);
  });

  test(
      'chave gerada por grupo (campo ausente no bracketConfig) vence a '
      'categoria salva no modo novo', () {
    final data = torneio(
      categoryOverall: 8,
      categoryOps: {
        'cat-1': {
          'bracketStatus': 'published',
          'bracketConfig': {'qualifiersPerGroup': 2},
        },
      },
    );

    expect(overallOf(data), 0);
  });

  test('categoryOps sem bracketConfig (só seeds) cai na categoria', () {
    final data = torneio(
      categoryOverall: 4,
      categoryOps: {
        'cat-1': {
          'seeds': ['a', 'b'],
        },
      },
    );

    expect(overallOf(data), 4);
  });

  test('bracketConfig de OUTRA categoria não interfere', () {
    final data = torneio(
      categoryOverall: 4,
      categoryOps: {
        'cat-2': {
          'bracketConfig': {'qualifiersPerGroup': 2},
        },
      },
    );

    expect(overallOf(data), 4);
  });

  test('valor que não é total positivo vira por grupo', () {
    expect(overallOf(torneio(categoryOverall: 0)), 0);
    expect(overallOf(torneio(categoryOverall: -8)), 0);
    expect(overallOf(torneio(categoryOverall: '8')), 0);
  });

  test('o modo novo não mexe no valor de compatibilidade por grupo', () {
    final data = torneio(
      categoryOverall: 8,
      categoryOps: {
        'cat-1': {
          'bracketConfig': {'qualifiersPerGroup': 3, 'overallQualifiers': 8},
        },
      },
    );
    final offer = TournamentDocumentMapper.detailFromMap('t1', data)
        .categoryOffers
        .single;

    expect(offer.qualifiersPerGroup, 3);
    expect(offer.overallQualifiers, 8);
  });
}
