import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_logic.dart';

import 'tournament_poster_test_support.dart';

const _paid = UserCategoryRegistration(registrationId: 'r', isPaid: true);
const _unpaid = UserCategoryRegistration(registrationId: 'r', isPaid: false);
const _paidNoPair = UserCategoryRegistration(
  registrationId: 'r',
  isPaid: true,
  partnerPending: true,
);

TournamentPosterView _view({
  TournamentDetail? tournament,
  DateTime? now,
  bool resolved = true,
  Map<String, UserCategoryRegistration> registrations = const {},
  Map<String, bool> waitlist = const {},
  String? selected,
  Set<String> passes = const {},
  List<TournamentMatchCardViewModel> cards = const [],
  TournamentReviewCtaState review = TournamentReviewCtaState.none,
}) => buildTournamentPosterView(
  TournamentPosterInput(
    tournament: tournament ?? posterTournament(),
    now: now ?? posterNow,
    registrationResolved: resolved,
    registrationsByCategoryId: registrations,
    waitlistByCategoryId: waitlist,
    selectedCategoryId: selected,
    spotPassCategoryIds: passes,
    cards: cards,
    teamIdsByCategoryId: cards.isEmpty ? const {} : const {'fem': 'me'},
    reviewState: review,
    reviewClosesLabel: '24/01',
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('visitante: inscrever a partir do menor preço ainda aberto', () {
    final action = _view(
      tournament: posterTournament(
        price: 50,
        offers: [
          posterOffer(fee: 50, closed: true),
          posterOffer(id: 'a', fee: 140),
          posterOffer(id: 'b', fee: 120),
        ],
      ),
    ).action;
    expect(action.kind, PosterActionKind.register);
    expect(action.label, 'Inscrever minha dupla');
    expect(action.caption, 'a partir de');
    expect(action.value, r'R$ 120');
    expect(action.categoryId, isNull);
  });

  test('gratuito não diz "a partir de"', () {
    final action = _view(
      tournament: posterTournament(price: 0, offers: [posterOffer(fee: 0)]),
    ).action;
    expect((action.caption, action.value), ('Inscrição', 'Gratuita'));
  });

  test('rótulo segue a composição das categorias', () {
    String label(List<int?> sizes) => _view(
      tournament: posterTournament(
        offers: [for (final s in sizes) posterOffer(teamSize: s)],
      ),
    ).action.label;
    expect(label([null, 2]), 'Inscrever minha dupla');
    expect(label([3, 4]), 'Inscrever minha equipe');
    expect(label([1]), 'Fazer minha inscrição');
    expect(label([null, 4]), 'Fazer minha inscrição');
    expect(label([]), 'Inscrever minha dupla');
  });

  test('categoria marcada leva nome e preço dela', () {
    final action = _view(selected: 'fem').action;
    expect(action.kind, PosterActionKind.register);
    expect(action.label, 'Inscrever');
    expect(action.caption, 'Feminino Iniciante');
    expect(action.value, r'R$ 120');
    expect(action.categoryId, 'fem');
  });

  test('lotado: sem marcar não há ação; marcando a fila, entra nela', () {
    final full = posterTournament(offers: [posterOffer(left: 0)]);
    expect(_view(tournament: full).action.kind, PosterActionKind.none);
    final queue = _view(tournament: full, selected: 'fem').action;
    expect(queue.kind, PosterActionKind.waitlist);
    expect(queue.label, 'Entrar na fila');
    expect(queue.categoryId, 'fem');
  });

  test('lotado sem fila não oferece nada nem marcando', () {
    final full = posterTournament(
      offers: [posterOffer(left: 0, waitlist: false)],
    );
    expect(
      _view(tournament: full, selected: 'fem').action.kind,
      PosterActionKind.none,
    );
  });

  test('capacidade indefinida segue oferecendo inscrição', () {
    final t = posterTournament(offers: [posterOffer(max: 0, left: 0)]);
    expect(_view(tournament: t).action.kind, PosterActionKind.register);
  });

  test('inscrição incompleta continua, mesmo com o torneio lotado', () {
    final full = posterTournament(
      offers: [
        posterOffer(left: 0),
        posterOffer(id: 'mix', left: 0),
      ],
    );
    for (final registration in [_unpaid, _paidNoPair]) {
      final action = _view(
        tournament: full,
        registrations: {'fem': _paid, 'mix': registration},
      ).action;
      expect(action.kind, PosterActionKind.continueRegistration);
      expect(action.label, 'Continuar inscrição');
      expect(action.categoryId, 'mix');
    }
  });

  test('confirmada e paga: sem ação', () {
    expect(
      _view(registrations: const {'fem': _paid}, selected: 'fem').action.kind,
      PosterActionKind.none,
    );
  });

  test('fila não é inscrição a continuar', () {
    final action = _view(
      tournament: posterTournament(
        offers: [
          posterOffer(left: 0),
          posterOffer(id: 'mix'),
        ],
      ),
      registrations: const {'fem': _unpaid},
      waitlist: const {'fem': true},
    ).action;
    expect(action.kind, PosterActionKind.register);
  });

  test('nada a oferecer: não resolvido, em breve, fechado, cancelado', () {
    final views = [
      _view(resolved: false),
      _view(tournament: posterTournament(opensAt: DateTime(2027, 1, 5))),
      _view(
        tournament: posterTournament(
          status: TournamentListingStatus.bracketsReady,
          raw: 'closed',
        ),
        registrations: const {'fem': _unpaid},
      ),
      _view(
        tournament: posterTournament(
          status: TournamentListingStatus.ended,
          raw: 'cancelled',
        ),
        review: TournamentReviewCtaState.pending,
      ),
    ];
    for (final view in views) {
      expect(view.action.kind, PosterActionKind.none);
    }
  });

  test('jogo hoje leva ao Focus, mesmo já jogado', () {
    for (final status in [
      TournamentMatchStatus.scheduled,
      TournamentMatchStatus.completed,
    ]) {
      final view = _view(
        now: posterGameDay,
        registrations: const {'fem': _unpaid},
        cards: [posterCard('m', at: eventAt(13), status: status)],
      );
      expect(view.action.kind, PosterActionKind.focus);
      expect(view.action.label, 'Entrar no Modo Focus');
      expect(view.showFocusEntry, isTrue);
    }
  });

  test('concluído pede avaliação só com convite pendente', () {
    final done = posterTournament(status: TournamentListingStatus.completed);
    for (final state in TournamentReviewCtaState.values) {
      final action = _view(
        tournament: done,
        now: DateTime(2027, 1, 20),
        review: state,
      ).action;
      if (state != TournamentReviewCtaState.pending) {
        expect(action.kind, PosterActionKind.none, reason: '$state');
        continue;
      }
      expect(action.kind, PosterActionKind.review);
      expect(action.label, 'Avaliar torneio');
      expect(action.caption, 'Leva 10 segundos');
      expect(action.value, 'fecha em 24/01');
    }
  });

  test('rodapé e palpites dependem de confronto definido', () {
    final before = _view();
    expect(before.predictionsOpen, isFalse);
    expect(
      before.footnote,
      'Grupos, jogos e palpites aparecem aqui quando os confrontos forem '
      'definidos.',
    );
    final drawn = _view(cards: [posterCard('m')]);
    expect(drawn.predictionsOpen, isTrue);
    expect(drawn.footnote, isNull);
    expect(_view(now: posterGameDay).footnote, isNull);
  });

  test('prazo vencido: só continua a inscrição que já reservou vaga', () {
    final late = posterTournament(
      offers: [
        posterOffer(),
        posterOffer(id: 'mix'),
      ],
      closesAt: DateTime(2026, 12, 20),
    );
    expect(_view(tournament: late).action.kind, PosterActionKind.none);
    expect(
      _view(tournament: late, selected: 'fem').action.kind,
      PosterActionKind.none,
    );
    expect(
      _view(
        tournament: late,
        registrations: const {'fem': _unpaid},
      ).action.kind,
      PosterActionKind.continueRegistration,
    );
  });

  test('confirmada numa categoria: marcar outra oferece a outra', () {
    final t = posterTournament(
      offers: [
        posterOffer(),
        posterOffer(id: 'mix', name: 'Misto'),
        posterOffer(id: 'cheia', left: 0),
      ],
    );
    PosterAction actionOf(String? selected) => _view(
      tournament: t,
      registrations: const {'fem': _paid},
      selected: selected,
    ).action;
    expect(actionOf('mix').kind, PosterActionKind.register);
    expect(actionOf('mix').categoryId, 'mix');
    expect(actionOf('cheia').kind, PosterActionKind.waitlist);
    expect(actionOf('fem').kind, PosterActionKind.none);
    expect(actionOf(null).kind, PosterActionKind.none);
  });

  test('passe de vaga reabre a inscrição do torneio lotado', () {
    final full = posterTournament(
      offers: [
        posterOffer(left: 0, fee: 90),
        posterOffer(id: 'mix', left: 0, fee: 140),
      ],
    );
    final open = _view(tournament: full, passes: const {'mix'}).action;
    expect(open.kind, PosterActionKind.register);
    expect(open.value, r'R$ 140');
    final marked = _view(
      tournament: full,
      passes: const {'mix'},
      selected: 'mix',
    ).action;
    expect(marked.kind, PosterActionKind.register);
    expect(marked.categoryId, 'mix');
  });

  test('passe não fura prazo nem categoria encerrada, como no servidor', () {
    for (final t in [
      posterTournament(
        offers: [posterOffer(left: 0)],
        closesAt: DateTime(2026, 12, 20),
      ),
      posterTournament(offers: [posterOffer(left: 0, closed: true)]),
    ]) {
      for (final selected in [null, 'fem']) {
        expect(
          _view(
            tournament: t,
            passes: const {'fem'},
            selected: selected,
          ).action.kind,
          PosterActionKind.none,
        );
      }
    }
  });

  test('evento já passado com status open não oferece inscrição', () {
    final past = posterTournament(singleDay: true);
    final now = DateTime(2027, 1, 19, 10);
    expect(
      _view(tournament: past, now: now).action.kind,
      PosterActionKind.none,
    );
    expect(
      _view(
        tournament: past,
        now: now,
        registrations: const {'fem': _unpaid},
      ).action.kind,
      PosterActionKind.none,
    );
    expect(
      _view(tournament: past, now: now, selected: 'fem').action.kind,
      PosterActionKind.none,
    );
  });
}
