import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/category_age_eligibility.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/registration_eligibility_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';

import 'tournament_poster_test_support.dart';

const _paid = UserCategoryRegistration(registrationId: 'r', isPaid: true);
const _unpaid = UserCategoryRegistration(registrationId: 'r', isPaid: false);

TournamentPosterView _view(
  TournamentDetail t, {
  DateTime? now,
  AthleteProfile? profile,
  Map<String, int>? counts,
  Map<String, UserCategoryRegistration> registrations = const {},
  Map<String, bool> waitlist = const {},
  String? selected,
  Set<String> passes = const {},
}) => buildTournamentPosterView(
  TournamentPosterInput(
    tournament: t,
    now: now ?? posterNow,
    profile: profile,
    profileResolved: profile != null,
    enrollmentByCategoryId: counts ?? const {},
    enrollmentCountsResolved: counts != null,
    registrationsByCategoryId: registrations,
    waitlistByCategoryId: waitlist,
    registrationResolved: true,
    selectedCategoryId: selected,
    spotPassCategoryIds: passes,
  ),
);

PosterCategory _category(
  TournamentCategoryOffer offer, {
  AthleteProfile? profile,
  Map<String, int>? counts,
  Map<String, UserCategoryRegistration> registrations = const {},
  Map<String, bool> waitlist = const {},
}) => _view(
  posterTournament(offers: [offer]),
  profile: profile,
  counts: counts,
  registrations: registrations,
  waitlist: waitlist,
).categories.single;

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('textos do cartão', () {
    test('composição, formato, preço, prêmio e vagas', () {
      final c = _category(
        posterOffer(
          prizes: [
            posterPrize('2', 450),
            posterPrize('1', 900),
            posterPrize('3', 150),
          ],
        ),
      );
      expect(c.kindLine, 'Dupla feminina · Grupos + mata-mata');
      expect(c.priceLabel, r'R$ 120');
      expect(c.priceCaption, 'por dupla');
      expect(c.prizeLabel, r'R$ 1.500');
      expect(c.spotsLabel, '4 vagas restantes');
      expect(c.spotsCounter, '12/16');
      expect(
        [for (final p in c.prizes) (p.positionLabel, p.amountLabel)],
        [('1º', r'R$ 900'), ('2º', r'R$ 450'), ('3º', r'R$ 150')],
      );
      expect(c.prizes.first.highlight, isTrue);
    });

    test('equipe, individual, gratuita e centavos', () {
      final trio = _category(
        posterOffer(teamSize: 3, gender: 'mixed', fee: 99.9, format: ''),
      );
      expect(trio.kindLine, 'Trio misto');
      expect(trio.priceLabel, r'R$ 99,90');
      expect(trio.priceCaption, 'por equipe');
      final solo = _category(posterOffer(teamSize: 1, fee: 0));
      expect(solo.kindLine, startsWith('Individual feminino'));
      expect(solo.priceLabel, 'Gratuita');
      expect(solo.priceCaption, '');
    });

    test('última vaga, lotada e capacidade indefinida', () {
      expect(_category(posterOffer(left: 1)).spotsLabel, 'Última vaga');
      expect(_category(posterOffer(left: 1)).spotsTone, SpotlightTone.pending);
      expect(_category(posterOffer(left: 0)).spotsLabel, 'Lotada');
      final open = _category(posterOffer(max: 0, left: 0));
      expect(open.spotsLabel, 'Vagas a confirmar');
      expect(open.spotsCounter, isNull);
      expect(open.total, 0);
      expect(open.action, PosterCategoryAction.register);
    });

    test('legado: contagem viva pela chave com o NOME da categoria', () {
      final c = _category(
        posterOffer(left: 16),
        counts: const {'Feminino Iniciante': 7},
      );
      expect(c.enrolled, 7);
      expect(c.spotsLabel, '9 vagas restantes');
    });
  });

  group('selo', () {
    final athlete = posterProfile();

    void expectChip(PosterCategory c, String? label, SpotlightTone tone) {
      expect((c.chipLabel, c.chipTone), (label, tone));
    }

    test('elegível', () {
      final c = _category(posterOffer(), profile: athlete);
      expectChip(c, 'Você pode jogar', SpotlightTone.win);
      expect(c.selectable, isTrue);
      expect(c.blockedMessage, isNull);
    });

    test('perfil não resolvido nunca bloqueia nem libera', () {
      final offer = posterOffer(
        gender: 'male',
        minLevel: 'open',
        ageMode: 'max',
        ageMax: 18,
      );
      for (final input in [
        TournamentPosterInput(
          tournament: posterTournament(offers: [offer]),
          now: posterNow,
        ),
        // Dado velho enquanto recarrega: ainda não vale como resposta.
        TournamentPosterInput(
          tournament: posterTournament(offers: [offer]),
          now: posterNow,
          profile: athlete,
        ),
        // Resolvido sem perfil: visitante.
        TournamentPosterInput(
          tournament: posterTournament(offers: [offer]),
          now: posterNow,
          profileResolved: true,
        ),
      ]) {
        final c = buildTournamentPosterView(input).categories.single;
        expect(c.chipLabel, isNull);
        expect(c.blockedMessage, isNull);
        expect(c.selectable, isTrue);
      }
    });

    test('bloqueios de perfil têm frase curta e frase inteira', () {
      final cases = <String, TournamentCategoryOffer>{
        'Só masculino': posterOffer(gender: 'male'),
        'Informe seu nascimento': posterOffer(ageMode: 'max', ageMax: 18),
        'Pede nível mínimo': posterOffer(minLevel: 'avancado_1'),
        'Abaixo do seu nível': posterOffer(level: 'iniciante_1'),
      };
      cases.forEach((label, offer) {
        final c = _category(offer, profile: athlete);
        expectChip(c, label, SpotlightTone.muted);
        expect(c.blockedMessage, isNotEmpty, reason: label);
        expect(c.selectable, isFalse, reason: label);
      });
      expectChip(
        _category(posterOffer(), profile: posterProfile(gender: 'Masculino')),
        'Só feminino',
        SpotlightTone.muted,
      );
      expectChip(
        _category(
          posterOffer(ageMode: 'max', ageMax: 18),
          profile: posterProfile(birthDate: '1990-05-10'),
        ),
        'Fora da faixa etária',
        SpotlightTone.muted,
      );
    });

    test('lotada com fila continua escolhível; sem fila, não', () {
      final queue = _category(posterOffer(left: 0), profile: athlete);
      expectChip(queue, 'Lista de espera', SpotlightTone.pending);
      expect(queue.action, PosterCategoryAction.waitlist);
      expect(queue.selectable, isTrue);
      final full = _category(
        posterOffer(left: 0, waitlist: false),
        profile: athlete,
      );
      expectChip(full, 'Lotada', SpotlightTone.muted);
      expect(full.blockedMessage, 'Esta categoria está lotada.');
      expect(full.selectable, isFalse);
    });

    test('bloqueio de perfil vem antes de lotada, com a frase dele', () {
      final c = _category(
        posterOffer(gender: 'male', left: 0, waitlist: false),
        profile: athlete,
      );
      expect(c.chipLabel, 'Só masculino');
      expect(c.blockedMessage, contains('gênero'));
    });

    test('passe de vaga libera só a lotação', () {
      PosterCategory withPass(
        TournamentCategoryOffer offer, {
        Map<String, UserCategoryRegistration> registrations = const {},
        DateTime? closesAt,
      }) => _view(
        posterTournament(offers: [offer], closesAt: closesAt),
        profile: athlete,
        registrations: registrations,
        passes: const {'fem'},
      ).categories.single;

      for (final waitlist in [true, false]) {
        final c = withPass(posterOffer(left: 0, waitlist: waitlist));
        expectChip(c, 'Vaga liberada para você', SpotlightTone.win);
        expect(c.action, PosterCategoryAction.register);
        expect(c.selectable, isTrue);
      }
      final blocked = withPass(posterOffer(gender: 'male', left: 0));
      expect(blocked.chipLabel, 'Só masculino');
      expect(blocked.selectable, isFalse);
      expect(withPass(posterOffer(closed: true)).chipLabel, 'Encerrada');
      final late = withPass(posterOffer(), closesAt: DateTime(2026, 12, 20));
      expect(late.chipLabel, 'Encerrada');
      expect(late.selectable, isFalse);
      final mine = withPass(
        posterOffer(left: 0),
        registrations: const {'fem': _paid},
      );
      expect(mine.chipLabel, 'Sua categoria');
    });

    test('inscrito e fila vencem tudo e não são escolhíveis', () {
      final mine = _category(
        posterOffer(gender: 'male', closed: true),
        profile: athlete,
        registrations: const {'fem': _unpaid},
      );
      expectChip(mine, 'Sua categoria', SpotlightTone.brand);
      expect(mine.isMine, isTrue);
      expect(mine.action, PosterCategoryAction.viewRegistration);
      expect(mine.blockedMessage, isNull);
      final waiting = _category(
        posterOffer(left: 0),
        registrations: const {'fem': _unpaid},
        waitlist: const {'fem': true},
      );
      expectChip(waiting, 'Na fila de espera', SpotlightTone.pending);
      expect(waiting.isMine, isTrue);
      expect(waiting.selectable, isFalse);
    });

    test('encerrada: pela categoria, pelo prazo e pelo torneio', () {
      final byCategory = _category(posterOffer(closed: true));
      expect(byCategory.chipLabel, 'Encerrada');
      final byDeadline = _view(
        posterTournament(closesAt: DateTime(2026, 12, 20)),
        profile: athlete,
      ).categories.single;
      expect(byDeadline.chipLabel, 'Encerrada');
      final byTournament = _view(
        posterTournament(
          status: TournamentListingStatus.bracketsReady,
          raw: 'closed',
        ),
        profile: posterProfile(gender: 'Masculino'),
      ).categories.single;
      expect(byTournament.chipLabel, 'Encerrada');
      for (final c in [byCategory, byDeadline, byTournament]) {
        expect(c.selectable, isFalse);
        expect(c.blockedMessage, contains('inscri'));
      }
    });

    test('programado sem data de abertura também é em breve', () {
      final view = _view(
        posterTournament(
          status: TournamentListingStatus.scheduled,
          raw: 'programado',
          offers: [posterOffer(gender: 'male')],
        ),
        profile: athlete,
      );
      final c = view.categories.single;
      expect(c.chipLabel, 'Em breve');
      expect(c.blockedMessage, 'As inscrições ainda não abriram.');
      expect(view.capacity!.note, isNull);
    });

    test('prêmio zerado não vira linha', () {
      final c = _category(
        posterOffer(prizes: [posterPrize('1', 900), posterPrize('2', 0)]),
      );
      expect(c.prizes, hasLength(1));
    });

    test('em breve, antes do bloqueio de perfil', () {
      final c = _view(
        posterTournament(
          offers: [posterOffer(gender: 'male')],
          opensAt: DateTime(2027, 1, 5, 12),
        ),
        profile: athlete,
      ).categories.single;
      expect(c.chipLabel, 'Em breve');
      expect(c.action, PosterCategoryAction.none);
      expect(c.blockedMessage, contains('05/01 às 12:00'));
    });
  });

  test('só a categoria marcada e escolhível fica selecionada', () {
    final offers = [posterOffer(), posterOffer(id: 'x', closed: true)];
    final t = posterTournament(offers: offers);
    expect(
      [for (final c in _view(t, selected: 'fem').categories) c.selected],
      [true, false],
    );
    expect(_view(t, selected: 'x').categories.any((c) => c.selected), isFalse);
  });

  test('durante o evento: ordem do organizador, ao vivo e quem joga', () {
    final view = buildTournamentPosterView(
      TournamentPosterInput(
        tournament: posterTournament(
          status: TournamentListingStatus.live,
          offers: [
            posterOffer(),
            posterOffer(id: 'masc', name: 'Masculino'),
            posterOffer(id: 'mix', name: 'Misto', completed: true),
            posterOffer(id: 'open', name: 'Open'),
          ],
        ),
        now: posterGameDay,
        registrationsByCategoryId: const {'fem': _paid, 'open': _unpaid},
        waitlistByCategoryId: const {'open': true},
        cards: [
          for (final category in ['fem', 'Masculino'])
            posterCard(
              category,
              a: 'rj',
              category: category,
              status: TournamentMatchStatus.inProgress,
            ),
        ],
      ),
    );
    expect(
      [
        for (final c in view.categories)
          (c.id, c.playsHere, c.liveCount, c.isCompleted),
      ],
      // Na fila de espera do Open: é dele, mas não joga.
      [
        ('fem', true, 1, false),
        ('masc', false, 1, false),
        ('mix', false, 0, true),
        ('open', false, 0, false),
      ],
    );
    final schedule = view.schedule!;
    expect(schedule.mine.single.mineLabel, 'Você joga aqui');
    expect(schedule.mine.single.badge, '1 ao vivo');
    expect(
      [
        for (final group in schedule.groups)
          for (final row in group.rows) (row.category.id, row.badge),
      ],
      [('masc', '1 ao vivo'), ('mix', 'Encerrada'), ('open', null)],
    );
    expect(_view(posterTournament()).schedule, isNull);
  });

  group('premiação', () {
    test('sem dinheiro é nula', () {
      expect(_view(posterTournament()).prizes, isNull);
    });

    test('por categoria, com as posições que existem', () {
      final prizes = _view(
        posterTournament(
          offers: [
            posterOffer(prizes: [posterPrize('1', 900), posterPrize('2', 450)]),
            posterOffer(id: 'masc', prizes: [posterPrize('1', 1650)]),
            posterOffer(id: 'mix'),
          ],
        ),
      ).prizes!;
      expect(prizes.totalLabel, r'R$ 3.000');
      expect(prizes.caption, 'em prêmios, divididos por categoria');
      expect([for (final r in prizes.rows) r.categoryId], ['fem', 'masc']);
      final row = prizes.rows.first;
      expect((row.first, row.second, row.third), (r'R$ 900', r'R$ 450', null));
    });

    test('só do torneio: total sem linhas', () {
      final prizes = _view(
        posterTournament(
          prizes: const [TournamentPrize(position: '1', value: 500)],
        ),
      ).prizes!;
      expect(prizes.totalLabel, r'R$ 500');
      expect(prizes.caption, 'em prêmios');
      expect(prizes.rows, isEmpty);
    });
  });

  group('vagas do torneio', () {
    PosterCapacity capacityOf(TournamentDetail t) => _view(t).capacity!;

    test('soma, unidade e prazo', () {
      final c = capacityOf(
        posterTournament(
          offers: [
            posterOffer(),
            posterOffer(id: 'm', left: 6),
          ],
          closesAt: DateTime(2027, 1, 14, 23, 59),
        ),
      );
      expect(c.label, '10 vagas restantes');
      expect(c.counter, '22/32 duplas');
      expect(c.fill, closeTo(22 / 32, 0.001));
      expect(c.tone, SpotlightTone.win);
      expect(c.note, 'Inscrições até qui 14 jan, 23:59');
    });

    test('unidade: equipes, atletas e mistura', () {
      String? counter(List<int?> sizes) => capacityOf(
        posterTournament(
          offers: [for (final s in sizes) posterOffer(teamSize: s)],
        ),
      ).counter;
      expect(counter([4, 3]), '24/32 equipes');
      expect(counter([1]), '12/16 atletas');
      expect(counter([1, null]), '24/32 inscrições');
    });

    test('amarelo só a partir de 90%, cinza lotado', () {
      PosterCapacity withLeft(int left) => capacityOf(
        posterTournament(offers: [posterOffer(max: 20, left: left)]),
      );
      expect(withLeft(3).tone, SpotlightTone.win);
      expect(withLeft(2).tone, SpotlightTone.pending);
      expect(withLeft(1).label, 'Última vaga');
      expect(withLeft(0).tone, SpotlightTone.muted);
      expect(withLeft(0).label, 'Lotado');
    });

    test('sem capacidade não há contador nem barra', () {
      final c = capacityOf(posterTournament(offers: [posterOffer(max: 0)]));
      expect(c.label, 'Vagas a confirmar');
      expect(c.counter, isNull);
      expect(c.fill, isNull);
    });

    test('nota de abertura, de prazo vencido e de encerrado', () {
      expect(
        capacityOf(posterTournament(opensAt: DateTime(2027, 1, 5, 12))).note,
        'Inscrições abrem em 05/01 às 12:00',
      );
      expect(
        capacityOf(posterTournament(closesAt: DateTime(2026, 12, 20))).note,
        'Inscrições encerradas',
      );
      expect(
        capacityOf(
          posterTournament(
            status: TournamentListingStatus.bracketsReady,
            raw: 'closed',
          ),
        ).note,
        'Inscrições encerradas',
      );
      expect(capacityOf(posterTournament()).note, isNull);
    });

    test('some durante o evento e para quem já se inscreveu', () {
      expect(_view(posterTournament(), now: posterGameDay).capacity, isNull);
      expect(
        _view(posterTournament(), registrations: const {'fem': _paid}).capacity,
        isNull,
      );
    });
  });

  group('minha inscrição', () {
    PosterMyStatus? statusOf(
      Map<String, UserCategoryRegistration> registrations, {
      Map<String, bool> waitlist = const {},
      TournamentDetail? tournament,
      int? teamSize,
    }) => _view(
      tournament ??
          posterTournament(
            offers: [
              posterOffer(teamSize: teamSize),
              posterOffer(id: 'mix', name: 'Misto Livre'),
            ],
          ),
      registrations: registrations,
      waitlist: waitlist,
    ).myStatus;

    test('sem inscrição é nulo', () => expect(statusOf(const {}), isNull));

    test('confirmada, falta pagar, falta aceite e fila', () {
      const pair = UserCategoryRegistration(
        registrationId: 'r',
        isPaid: false,
        partnerPending: true,
      );
      final paid = statusOf(const {'fem': _paid})!;
      expect(paid.title, 'Inscrição confirmada');
      expect(paid.tone, SpotlightTone.win);
      expect(paid.detail, 'Feminino Iniciante');
      expect(paid.categoryId, 'fem');
      expect(
        statusOf(const {'fem': _unpaid})!.title,
        'Falta pagar a inscrição',
      );
      expect(
        statusOf(const {'fem': pair})!.title,
        'Falta sua dupla aceitar o convite',
      );
      expect(
        statusOf(const {'fem': pair}, teamSize: 4)!.title,
        'Falta completar a equipe',
      );
      expect(
        statusOf(const {'fem': pair}, waitlist: const {'fem': true})!.title,
        'Você está na fila de espera',
      );
    });

    test('várias categorias: vale a pendência que pede ação', () {
      final status = statusOf(
        const {'fem': _unpaid, 'mix': _unpaid},
        waitlist: const {'fem': true},
      )!;
      expect(status.title, 'Falta pagar a inscrição');
      expect(status.detail, '2 categorias');
      expect(status.categoryId, isNull);
    });

    test('cancelado não cobra pagamento de ninguém', () {
      final status = statusOf(
        const {'fem': _unpaid},
        tournament: posterTournament(
          status: TournamentListingStatus.ended,
          raw: 'cancelled',
        ),
      )!;
      expect(status.title, 'Sua inscrição');
      expect(status.tone, SpotlightTone.muted);
    });
  });

  test('registrationEligibilityFor reúne nível, idade e gênero', () {
    final result = registrationEligibilityFor(
      offer: posterOffer(
        gender: 'male',
        minLevel: 'avancado_1',
        ageMode: 'max',
        ageMax: 18,
      ),
      profile: posterProfile(),
      tournament: posterTournament(),
    );
    expect(result.genderBlocked, isTrue);
    expect(result.belowMinLevel, isTrue);
    expect(result.levelBlocked, isTrue);
    expect(result.ageEligibility, AgeEligibility.missingBirthDate);
  });
}
