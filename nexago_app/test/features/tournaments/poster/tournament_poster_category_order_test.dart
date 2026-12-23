// Ordem do atleta, "Do seu nível", a linha de apoio e o preço da barra.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/category_filter.dart';
import 'package:nexago_app/features/tournaments/domain/category_level_eligibility.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';

import 'tournament_poster_test_support.dart';

const _registered = UserCategoryRegistration(registrationId: 'r', isPaid: true);

TournamentPosterView _view(
  List<TournamentCategoryOffer> offers, {
  AthleteProfile? profile,
  Map<String, UserCategoryRegistration> registrations = const {},
  Set<String> passes = const {},
  DateTime? closesAt,
}) => buildTournamentPosterView(
  TournamentPosterInput(
    tournament: posterTournament(offers: offers, closesAt: closesAt),
    now: posterNow,
    profile: profile,
    profileResolved: profile != null,
    registrationsByCategoryId: registrations,
    registrationResolved: true,
    spotPassCategoryIds: passes,
  ),
);

List<String> _ids(TournamentPosterView view) => [
  for (final category in view.categories) category.id,
];

/// Quem leva "Do seu nível".
List<String> _badged(TournamentPosterView view) => [
  for (final category in view.categories)
    if (category.chipLabel == 'Do seu nível') category.id,
];

/// Uma de cada situação, na ordem inversa da do atleta.
List<TournamentCategoryOffer> _everySituation() => [
  posterOffer(id: 'closed', closed: true),
  posterOffer(id: 'full', left: 0, waitlist: false),
  posterOffer(id: 'masc', gender: 'male'),
  posterOffer(id: 'low', level: 'iniciante_1'),
  posterOffer(id: 'queue', left: 0),
  posterOffer(id: 'open', level: 'open'),
  posterOffer(id: 'free'),
  posterOffer(id: 'level', level: 'intermediario_2'),
  posterOffer(id: 'pass', left: 0),
  posterOffer(id: 'mine'),
];

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('ordem do atleta', () {
    test('cada situação na sua faixa; o organizador desempata', () {
      final view = _view(
        _everySituation(),
        profile: posterProfile(),
        registrations: const {'mine': _registered},
        passes: const {'pass'},
      );
      expect(_ids(view), [
        'mine',
        'pass',
        'level',
        'open',
        'free',
        'queue',
        'masc',
        'low',
        'closed',
        'full',
      ]);
      expect(_badged(view), ['level']);
    });

    test('sem perfil resolvido ninguém é bloqueado nem do nível', () {
      final view = _view(
        _everySituation(),
        registrations: const {'mine': _registered},
        passes: const {'pass'},
      );
      expect(_ids(view), [
        'mine',
        'pass',
        'masc',
        'low',
        'open',
        'free',
        'level',
        'queue',
        'closed',
        'full',
      ]);
      expect(_badged(view), isEmpty);
      expect(
        view.categories.map((c) => c.standing),
        isNot(contains(PosterCategoryStanding.blocked)),
      );
    });

    test('encerrada de outro gênero conta como encerrada', () {
      final view = _view([
        posterOffer(id: 'a', gender: 'male', closed: true),
        posterOffer(id: 'b', gender: 'male'),
      ], profile: posterProfile());
      expect(_ids(view), ['b', 'a']);
    });
  });

  group('do seu nível', () {
    List<String> badgedFor(
      List<TournamentCategoryOffer> offers, {
      String level = 'intermediario_1',
    }) => _badged(_view(offers, profile: posterProfile(level: level)));

    test('o teto mais próximo entre as que dá para jogar', () {
      expect(
        badgedFor([
          posterOffer(id: 'open', level: 'open'),
          posterOffer(id: 'int2', level: 'intermediario_2'),
          posterOffer(id: 'int1', level: 'intermediario_1'),
          posterOffer(id: 'ini', level: 'iniciante_2'),
        ]),
        ['int1'],
      );
    });

    test('a do nível lotada ou só para homens não leva', () {
      expect(
        badgedFor([
          posterOffer(id: 'full', level: 'intermediario_1', left: 0),
          posterOffer(id: 'masc', level: 'intermediario_1', gender: 'male'),
        ]),
        isEmpty,
      );
    });

    test('empate: a primeira de um gênero só', () {
      expect(
        badgedFor([
          posterOffer(id: 'mix', level: 'intermediario_1', gender: 'mixed'),
          posterOffer(id: 'fem', level: 'intermediario_1'),
          posterOffer(id: 'fem2', level: 'intermediario_1'),
        ]),
        ['fem'],
      );
    });

    test('empate só entre mistas: nenhuma', () {
      expect(
        badgedFor([
          posterOffer(id: 'a', level: 'intermediario_1', gender: 'mixed'),
          posterOffer(id: 'b', level: 'intermediario_1', gender: 'mixed'),
        ]),
        isEmpty,
      );
    });

    test('sem nível declarado, livre ou de outra família: nenhuma', () {
      expect(badgedFor([posterOffer()]), isEmpty);
      expect(badgedFor([posterOffer(level: 'livre')]), isEmpty);
      expect(badgedFor([posterOffer(level: 'open')]), isEmpty);
      expect(badgedFor([posterOffer(level: 'open')], level: 'open'), ['fem']);
    });

    test('atleta sem nível não leva, embora possa jogar', () {
      final offers = [posterOffer(level: 'iniciante_1')];
      final view = _view(offers, profile: posterProfile(level: ''));
      expect(view.categories.single.chipLabel, 'Você pode jogar');
      expect(
        CategoryLevelEligibility.athleteLevelRank(posterProfile(level: '')),
        0,
      );
    });
  });

  group('linha de apoio', () {
    final athlete = posterProfile();

    test('quantas, e a do nível só quando ela é a primeira', () {
      final level = posterOffer(id: 'l', level: 'intermediario_1');
      expect(
        _view([posterOffer(), level], profile: athlete).categoriesHint,
        'Você pode entrar em 2. A do seu nível vem primeiro.',
      );
      expect(
        _view([posterOffer()], profile: athlete).categoriesHint,
        'Você pode entrar em 1.',
      );
      expect(
        _view(
          [posterOffer(), level],
          profile: athlete,
          registrations: const {'fem': _registered},
        ).categoriesHint,
        'Você pode entrar em 1.',
      );
    });

    test('nenhuma aberta; inscrito ou fora do prazo não precisa ouvir', () {
      final closed = posterOffer(id: 'x', closed: true);
      expect(
        _view([closed], profile: athlete).categoriesHint,
        'Nenhuma está aberta para você.',
      );
      expect(
        _view(
          [posterOffer(), closed],
          profile: athlete,
          registrations: const {'fem': _registered},
        ).categoriesHint,
        isNull,
      );
      expect(
        _view(
          [posterOffer()],
          profile: athlete,
          closesAt: DateTime(2026, 12, 20),
        ).categoriesHint,
        isNull,
      );
    });

    test('sem perfil: a frase de antes, só com o que escolher', () {
      expect(
        _view([posterOffer()]).categoriesHint,
        'Escolha a sua para se inscrever.',
      );
      expect(_view([posterOffer(closed: true)]).categoriesHint, isNull);
    });
  });

  test('"a partir de" só conta onde ele pode entrar', () {
    final offers = [
      posterOffer(id: 'low', fee: 80, level: 'iniciante_1'),
      posterOffer(id: 'masc', fee: 90, gender: 'male'),
      posterOffer(id: 'ok', fee: 160),
    ];
    expect(_view(offers, profile: posterProfile()).action.value, r'R$ 160');
    expect(_view(offers).action.value, r'R$ 80');
  });

  test('filtro: só os gêneros que existem, sem "Grupos"', () {
    List<String> labels(List<TournamentCategoryOffer> offers) => [
      for (final CategoryFilterOption option in _view(offers).categoryFilters)
        option.label,
    ];
    expect(
      labels([
        posterOffer(id: 'a', gender: 'male'),
        posterOffer(id: 'b'),
        posterOffer(id: 'c', gender: 'mixed'),
      ]),
      ['Todas', 'Masculino', 'Feminino', 'Misto'],
    );
    expect(labels([posterOffer(), posterOffer(id: 'b')]), isEmpty);
  });
}
