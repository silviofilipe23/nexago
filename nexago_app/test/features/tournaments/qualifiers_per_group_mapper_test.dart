import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_document_mapper.dart';

/// Classificados por grupo: mesma ordem do servidor
/// (`organizer-category-ops.ts`, geração da chave) —
/// `categoryOps[cat].bracketConfig.qualifiersPerGroup` (o que o organizador
/// escolheu ao gerar a chave/sorteio no portal) → `categories[].qualifiersPerGroup`
/// → 2.
void main() {
  Map<String, dynamic> torneio({
    int? categoryQualifiers,
    Map<String, dynamic>? categoryOps,
  }) =>
      {
        'name': 'Copa Teste',
        'categories': [
          {
            'id': 'cat-1',
            'categoryName': 'Dupla Masculina',
            if (categoryQualifiers != null)
              'qualifiersPerGroup': categoryQualifiers,
          },
        ],
        if (categoryOps != null) 'categoryOps': categoryOps,
      };

  int qualifiersOf(Map<String, dynamic> data) =>
      TournamentDocumentMapper.detailFromMap('t1', data)
          .categoryOffers
          .single
          .qualifiersPerGroup;

  test('sem nada configurado: 2, o padrão do servidor', () {
    expect(qualifiersOf(torneio()), 2);
  });

  test('sem chave gerada: vale o da categoria', () {
    expect(qualifiersOf(torneio(categoryQualifiers: 3)), 3);
  });

  test('chave gerada: o bracketConfig vence o da categoria', () {
    final data = torneio(
      categoryQualifiers: 2,
      categoryOps: {
        'cat-1': {
          'bracketStatus': 'published',
          'bracketConfig': {'qualifiersPerGroup': 1},
        },
      },
    );
    expect(qualifiersOf(data), 1);
  });

  test('bracketConfig sem qualifiersPerGroup (KOTC) cai na categoria', () {
    final data = torneio(
      categoryQualifiers: 3,
      categoryOps: {
        'cat-1': {
          'bracketConfig': {'qualifiersPerRound': 2},
        },
      },
    );
    expect(qualifiersOf(data), 3);
  });

  test('bracketConfig de outra categoria não vaza', () {
    final data = torneio(
      categoryQualifiers: 2,
      categoryOps: {
        'cat-2': {
          'bracketConfig': {'qualifiersPerGroup': 4},
        },
      },
    );
    expect(qualifiersOf(data), 2);
  });
}
