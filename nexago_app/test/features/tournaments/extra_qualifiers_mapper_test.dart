import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_document_mapper.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

/// "N por grupo + os X melhores Q-ésimos" — mesma ordem do servidor
/// (`resolveExtraQualifiers`): com a chave gerada (`bracketConfig` presente)
/// vale SÓ o que ela guarda; sem chave, vale a categoria; "melhores campanhas"
/// (`overallQualifiers` > 0) vence e zera o campo.
void main() {
  Map<String, dynamic> torneio({
    Object? categoryExtra,
    Object? categoryOverall,
    Map<String, dynamic>? categoryOps,
  }) =>
      {
        'name': 'Copa Teste',
        'categories': [
          {
            'id': 'cat-1',
            'categoryName': 'Dupla Mista',
            'bracketFormat': 'groups_knockout',
            'qualifiersPerGroup': 3,
            if (categoryExtra != null) 'extraQualifiers': categoryExtra,
            if (categoryOverall != null) 'overallQualifiers': categoryOverall,
          },
        ],
        if (categoryOps != null) 'categoryOps': categoryOps,
      };

  TournamentCategoryOffer offerOf(Map<String, dynamic> data) =>
      TournamentDocumentMapper.detailFromMap('t1', data).categoryOffers.single;

  test('sem nada configurado: 0', () {
    expect(offerOf(torneio()).extraQualifiers, 0);
  });

  test('sem chave gerada: vale o da categoria', () {
    final offer = offerOf(torneio(categoryExtra: 4));
    expect(offer.extraQualifiers, 4);
    expect(offer.qualifiersPerGroup, 3);
  });

  test('chave publicada: vale o do bracketConfig', () {
    final offer = offerOf(torneio(
      categoryExtra: 2,
      categoryOps: {
        'cat-1': {
          'bracketStatus': 'published',
          'bracketConfig': {'qualifiersPerGroup': 3, 'extraQualifiers': 4},
        },
      },
    ));
    expect(offer.extraQualifiers, 4);
  });

  test('chave gerada sem o campo vence a categoria (modo desligado)', () {
    final offer = offerOf(torneio(
      categoryExtra: 4,
      categoryOps: {
        'cat-1': {
          'bracketStatus': 'published',
          'bracketConfig': {'qualifiersPerGroup': 2},
        },
      },
    ));
    expect(offer.extraQualifiers, 0);
  });

  test('melhores campanhas vencem: extraQualifiers fica 0', () {
    final offer = offerOf(torneio(categoryExtra: 4, categoryOverall: 8));
    expect(offer.overallQualifiers, 8);
    expect(offer.extraQualifiers, 0);
  });

  test('valor inválido ou negativo vira 0', () {
    expect(offerOf(torneio(categoryExtra: -2)).extraQualifiers, 0);
    expect(offerOf(torneio(categoryExtra: 'quatro')).extraQualifiers, 0);
  });
}
