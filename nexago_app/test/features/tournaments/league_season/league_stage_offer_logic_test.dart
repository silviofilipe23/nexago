import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_stage_offer_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';

import '../poster/tournament_poster_test_support.dart';

LeagueStageOfferView _offer({
  TournamentDetail? tournament,
  Map<String, UserCategoryRegistration> registrations = const {},
  Map<String, bool> waitlist = const {},
  String gender = 'Feminino',
  String categoryId = 'fem',
  bool resolved = true,
}) => buildLeagueStageOffer(
  poster: buildTournamentPosterView(
    TournamentPosterInput(
      tournament: tournament ?? posterTournament(),
      now: posterNow,
      registrationsByCategoryId: registrations,
      waitlistByCategoryId: waitlist,
      registrationResolved: resolved,
      profile: posterProfile(gender: gender, level: 'iniciante'),
      profileResolved: true,
      selectedCategoryId: categoryId,
    ),
  ),
  categoryId: categoryId,
  stageLabel: 'Etapa 6',
);

const _paid = UserCategoryRegistration(registrationId: 'r1', isPaid: true);
const _unpaid = UserCategoryRegistration(registrationId: 'r1', isPaid: false);

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('pode se inscrever: categoria, preço, vagas e prazo', () {
    final offer = _offer(
      tournament: posterTournament(closesAt: DateTime(2027, 1, 14, 23, 59)),
    );

    final category = offer.category!;
    expect(category.categoryName, 'Feminino Iniciante');
    expect(category.priceLabel, r'R$ 120');
    expect(category.priceCaption, 'por dupla');
    expect(category.deadlineLabel, 'até qui 14 jan, 23:59');
    expect(category.spotsLabel, 'Sobram 4 vagas');
    expect(category.spotsCounter, '12/16 duplas');
    expect((category.enrolled, category.total), (12, 16));
    expect(category.tone, SpotlightTone.win);
    expect(category.blockedMessage, isNull);
    expect(offer.myStatus, isNull);
    expect(offer.action.kind, LeagueStageActionKind.register);
    expect(offer.action.label, 'Inscrever-se na Etapa 6');
    expect(offer.action.categoryId, 'fem');
    expect(offer.action.isPrimary, isTrue);
  });

  test('sem prazo, ou com abertura futura, não há "até"', () {
    expect(_offer().category!.deadlineLabel, isNull);
    final future = _offer(
      tournament: posterTournament(opensAt: DateTime(2027, 1, 5, 12)),
    );
    expect(future.category!.deadlineLabel, isNull);
    expect(future.action.kind, LeagueStageActionKind.openTournament);
  });

  test('última vaga, capacidade indefinida e inscrição gratuita', () {
    LeagueStageCategoryOffer categoryWith(TournamentCategoryOffer offer) =>
        _offer(tournament: posterTournament(offers: [offer])).category!;

    expect(categoryWith(posterOffer(left: 1)).spotsLabel, 'Última vaga');
    final unknown = categoryWith(posterOffer(max: 0, left: 0));
    expect(unknown.spotsLabel, 'Vagas a confirmar');
    expect(unknown.spotsCounter, isNull);
    final free = categoryWith(posterOffer(fee: 0, teamSize: 4));
    expect(free.priceLabel, 'Gratuita');
    expect(free.priceCaption, '');
    expect(free.spotsCounter, '12/16 equipes');
    expect(
      categoryWith(posterOffer(fee: 0, teamSize: 1)).spotsCounter,
      '12/16 atletas',
    );
  });

  test('lotada com fila', () {
    final offer = _offer(
      tournament: posterTournament(
        offers: [
          posterOffer(left: 0),
          posterOffer(id: 'x', name: 'Outra'),
        ],
      ),
    );
    expect(offer.category!.spotsLabel, 'Lotada');
    expect(offer.action.kind, LeagueStageActionKind.waitlist);
    expect(offer.action.label, 'Entrar na fila da Etapa 6');
    expect(offer.action.categoryId, 'fem');
  });

  test('inscrição pela metade', () {
    final offer = _offer(registrations: {'fem': _unpaid});
    expect(offer.myStatus, 'Falta pagar a inscrição');
    expect(offer.myStatusTone, SpotlightTone.pending);
    expect(offer.action.kind, LeagueStageActionKind.continueRegistration);
    expect(offer.action.label, 'Continuar inscrição');
    expect(offer.action.categoryId, 'fem');
  });

  test('inscrição confirmada', () {
    final offer = _offer(registrations: {'fem': _paid});
    expect(offer.myStatus, 'Inscrição confirmada');
    expect(offer.myStatusTone, SpotlightTone.win);
    expect(offer.action.kind, LeagueStageActionKind.viewRegistration);
    expect(offer.action.label, 'Ver minha inscrição');
    expect(offer.action.categoryId, 'fem');
    expect(offer.action.isPrimary, isFalse);
  });

  test('na fila de espera: vê a inscrição, não oferece outra categoria', () {
    final offer = _offer(
      tournament: posterTournament(
        offers: [
          posterOffer(left: 0),
          posterOffer(id: 'x', name: 'Outra'),
        ],
      ),
      registrations: {'fem': _unpaid},
      waitlist: {'fem': true},
    );
    expect(offer.myStatus, 'Você está na fila de espera');
    expect(offer.action.kind, LeagueStageActionKind.viewRegistration);
  });

  test('categoria bloqueada pelo perfil: abre a etapa', () {
    final offer = _offer(gender: 'Masculino');
    expect(offer.category!.blockedMessage, isNotNull);
    expect(offer.action.kind, LeagueStageActionKind.openTournament);
    expect(offer.action.label, 'Ver a etapa');
    expect(offer.action.categoryId, isNull);
  });

  test('torneio sem a categoria de quem olha', () {
    final offer = _offer(categoryId: 'nada');
    expect(offer.category, isNull);
    expect(offer.action.kind, LeagueStageActionKind.openTournament);
  });

  test('inscrições do atleta ainda carregando: nada a oferecer', () {
    expect(
      _offer(resolved: false).action.kind,
      LeagueStageActionKind.openTournament,
    );
  });

  test('foco e avaliação do Pôster não vêm para a liga', () {
    final view = buildTournamentPosterView(
      TournamentPosterInput(tournament: posterTournament(), now: posterNow),
    );
    for (final kind in [PosterActionKind.focus, PosterActionKind.review]) {
      final offer = buildLeagueStageOffer(
        poster: TournamentPosterView(
          moment: view.moment,
          header: view.header,
          facts: view.facts,
          venue: view.venue,
          action: PosterAction(kind: kind),
          myStatus: const PosterMyStatus(title: 'x', tone: SpotlightTone.win),
        ),
        categoryId: 'fem',
        stageLabel: 'Etapa 6',
      );
      expect(offer.action.kind, LeagueStageActionKind.openTournament);
    }
  });
}
