import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_category_key.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

void main() {
  TournamentCategoryOffer oferta(String id, String name) =>
      TournamentCategoryOffer(
        id: id,
        name: name,
        genderType: 'male',
        entryFee: 100,
        maxTeams: 8,
        spotsTotal: 8,
        spotsLeft: 8,
      );

  UserCategoryRegistration inscricao(String id) =>
      UserCategoryRegistration(registrationId: id, isPaid: false);

  test('id vence o nome quando a chave serve para as duas ofertas', () {
    final offers = [oferta('a', 'Open'), oferta('Open', 'Iniciante')];

    expect(offerForCategoryKey(offers, 'Open')?.id, 'Open');
  });

  test('chave vazia ou desconhecida não resolve oferta', () {
    final offers = [oferta('a', 'Open')];

    expect(offerForCategoryKey(offers, '  '), isNull);
    expect(offerForCategoryKey(offers, 'Removida'), isNull);
  });

  test('inscrição pelo id vence a gravada pelo nome', () {
    final registration = registrationForCategory(
      registrations: {
        'Open': inscricao('reg-nome'),
        'a': inscricao('reg-id'),
      },
      offers: [oferta('a', 'Open')],
      categoryId: 'a',
    );

    expect(registration?.registrationId, 'reg-id');
  });

  test('nome repetido em duas categorias conta em uma só', () {
    final offers = [oferta('a', 'Open'), oferta('b', 'Open')];
    final registrations = {'Open': inscricao('reg-1')};

    UserCategoryRegistration? em(String categoryId) => registrationForCategory(
      registrations: registrations,
      offers: offers,
      categoryId: categoryId,
    );

    expect(em('a')?.registrationId, 'reg-1');
    expect(em('b'), isNull);
  });
}
