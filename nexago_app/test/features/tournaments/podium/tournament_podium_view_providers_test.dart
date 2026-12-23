import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_providers.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_match_enrichment_service.dart';
import 'package:nexago_app/features/tournaments/domain/podium/podium_award.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import 'podium_view_fixtures.dart';

const _announced = VotingStandings(
  tournamentId: 't1',
  categoryId: 'fem',
  phase: VotingPhase.announced,
  awardLabel: 'Melhor jogadora da competição',
  winners: [VotingLeader(uid: 'u', name: 'Dani Farias', pct: 40)],
);

class _FakeEnrichment implements TournamentMatchEnrichmentService {
  final requested = <String>[];

  /// Quando preenchido, a leitura só responde depois dele.
  Completer<void>? gate;

  @override
  Future<List<TournamentMatchCardViewModel>> enrichMatches(
    List<TournamentMatch> matches,
  ) async {
    requested.addAll([for (final m in matches) m.teamAId]);
    await gate?.future;
    return [
      for (final m in matches)
        TournamentMatchCardViewModel(
          match: m,
          teamA: side(m.teamAId),
          teamB: side(m.teamBId),
        ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ProviderContainer _container({
  Stream<TournamentDetail?>? tournament,
  Stream<List<TournamentMatchCardViewModel>>? cards,
  Stream<Map<String, int>>? counts,
  Map<String, String> viewer = const {},
  VotingConfig? voting,
  _FakeEnrichment? enrichment,
}) {
  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith(
        (ref) => Stream.value(MockUser(uid: viewerUid)),
      ),
      tournamentDetailProvider.overrideWith(
        (ref, id) => tournament ?? Stream.value(tournamentOf(exampleOffers())),
      ),
      tournamentMatchCardsProvider.overrideWith(
        (ref, id) => cards ?? Stream.value(exampleCards()),
      ),
      tournamentUserTeamIdsByCategoryProvider.overrideWith(
        (ref, id) => Stream.value(viewer),
      ),
      tournamentCategoryEnrollmentCountsProvider.overrideWith(
        (ref, id) => counts ?? Stream.value(enrollment),
      ),
      votingConfigProvider.overrideWith((ref, id) => Stream.value(voting)),
      votingStandingsByCategoryProvider.overrideWith(
        (ref, id) => Stream.value(const {'fem': _announced}),
      ),
      tournamentMatchEnrichmentServiceProvider.overrideWithValue(
        enrichment ?? _FakeEnrichment(),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(tournamentPodiumViewProvider('t1'), (_, _) {});
  return container;
}

Future<AsyncValue<PodiumScreenView?>> _settled(
  ProviderContainer container,
) async {
  await pumpEventQueue();
  return container.read(tournamentPodiumViewProvider('t1'));
}

void main() {
  test('carrega enquanto o torneio não chegou', () async {
    final view = await _settled(
      _container(tournament: StreamController<TournamentDetail?>().stream),
    );

    expect(view.isLoading, isTrue);
  });

  test('carrega enquanto as partidas não chegaram, sem afirmar que não há '
      'pódio', () async {
    final view = await _settled(
      _container(
        cards: StreamController<List<TournamentMatchCardViewModel>>().stream,
      ),
    );

    expect(view.isLoading, isTrue);
    expect(view.hasValue, isFalse);
  });

  test('torneio não encontrado é nulo', () async {
    final view = await _settled(_container(tournament: Stream.value(null)));

    expect(view.hasValue, isTrue);
    expect(view.value, isNull);
  });

  test('erro nas partidas é erro, e não pódio vazio', () async {
    final view = await _settled(_container(cards: Stream.error('falhou')));

    expect(view.hasError, isTrue);
    expect(view.hasValue, isFalse);
  });

  test('pronto: junta torneio, partidas, atleta e contagem', () async {
    final view = await _settled(_container(viewer: {'fem': 'bia'}));

    final screen = view.requireValue!;
    final fem = screen.categoryById('fem')!;
    expect(screen.initialCategoryId, 'fem');
    expect(fem.steps[1].athletes.first.isViewer, isTrue);
    expect(fem.steps[0].panelSubtitle, '1º entre 6 duplas');
    expect(fem.award, isNull);
  });

  test('falha na contagem não derruba a tela', () async {
    final view = await _settled(_container(counts: Stream.error('falhou')));

    final fem = view.requireValue!.categoryById('fem')!;
    expect(fem.steps[0].panelSubtitle, '1º entre 6 duplas');
  });

  test('destaque anunciado entra na categoria', () async {
    final view = await _settled(
      _container(voting: const VotingConfig(enabled: true)),
    );

    final award = view.requireValue!.categoryById('fem')!.award!;
    expect(award.athleteName, 'Dani Farias');
    expect(award.caption, 'Melhor jogadora, eleita por votação');
  });

  test('King of the Court: busca o nome de quem subiu e do atleta', () async {
    const standing = ['carol', 'bia', 'tati', 'gabi', 'rosa'];
    final enrichment = _FakeEnrichment();
    final round = TournamentMatchCardViewModel(
      match: const TournamentMatch(
        id: 'koc',
        tournamentId: 't1',
        categoryId: 'fem',
        round: 1,
        matchType: 'koc_final',
        poolId: '',
        teamAId: '',
        teamBId: '',
        status: TournamentMatchStatus.completed,
        resultA: '',
        resultB: '',
        isGroupMatch: false,
        matchNumber: 1,
        winnerId: 'carol',
        kocTeamIds: standing,
        kocStandingTeamIds: standing,
      ),
      teamA: side(''),
      teamB: side(''),
    );

    final view = await _settled(
      _container(
        cards: Stream.value([round]),
        viewer: {'fem': 'rosa'},
        enrichment: enrichment,
      ),
    );

    final fem = view.requireValue!.categoryById('fem')!;
    // Quem subiu numa leitura; a equipe do atleta, à parte, sem repetir.
    expect(enrichment.requested, ['bia', 'carol', 'tati', 'rosa']);
    expect(fem.outsider!.athlete.isViewer, isTrue);
    expect(fem.steps[0].nameLines, ['Carol Nunes', 'Dani Farias']);
  });

  group('depois de pronta, a tela não volta a carregar', () {
    TournamentMatchCardViewModel finalRound(List<String> standing) =>
        TournamentMatchCardViewModel(
          match: TournamentMatch(
            id: 'koc',
            tournamentId: 't1',
            categoryId: 'fem',
            round: 1,
            matchType: 'koc_final',
            poolId: '',
            teamAId: '',
            teamBId: '',
            status: standing.isEmpty
                ? TournamentMatchStatus.inProgress
                : TournamentMatchStatus.completed,
            resultA: '',
            resultB: '',
            isGroupMatch: false,
            matchNumber: 1,
            winnerId: standing.firstOrNull,
            kocTeamIds: const ['carol', 'bia', 'tati', 'gabi'],
            kocStandingTeamIds: standing,
          ),
          teamA: side(''),
          teamB: side(''),
        );

    late StreamController<List<TournamentMatchCardViewModel>> cards;
    late _FakeEnrichment enrichment;
    late ProviderContainer container;
    late List<AsyncValue<PodiumScreenView?>> seen;

    setUp(() {
      cards = StreamController();
      addTearDown(cards.close);
      enrichment = _FakeEnrichment();
      container = _container(cards: cards.stream, enrichment: enrichment);
      seen = [];
      container.listen(
        tournamentPodiumViewProvider('t1'),
        (_, next) => seen.add(next),
      );
    });

    List<List<String>> namesIn(AsyncValue<PodiumScreenView?> view) => [
      for (final step in view.requireValue!.categoryById('fem')!.steps)
        step.nameLines,
    ];

    test('a final King of the Court encerra com a tela aberta', () async {
      cards.add([finalRound(const [])]);
      final before = await _settled(container);
      expect(before.requireValue!.categoryById('fem')!.steps, isEmpty);
      seen.clear();

      enrichment.gate = Completer();
      cards.add([
        finalRound(const ['carol', 'bia', 'tati', 'gabi']),
      ]);
      final waiting = await _settled(container);
      expect(waiting.hasValue, isTrue);

      enrichment.gate!.complete();
      final after = await _settled(container);
      expect(namesIn(after).first, ['Carol Nunes', 'Dani Farias']);
      expect(seen.where((v) => !v.hasValue), isEmpty);
      // Nem passa por um degrau sem nome.
      expect(
        seen.expand(namesIn).expand((lines) => lines),
        isNot(contains('Dupla sem nome')),
      );
    });

    test('a tabela da final é corrigida', () async {
      cards.add([
        finalRound(const ['carol', 'bia', 'tati', 'gabi']),
      ]);
      await _settled(container);
      seen.clear();

      cards.add([
        finalRound(const ['gabi', 'carol', 'bia', 'tati']),
      ]);
      final after = await _settled(container);

      expect(namesIn(after).first, ['Gabi Torres', 'Mel Duarte']);
      expect(seen.where((v) => !v.hasValue), isEmpty);
    });

    test('na primeira carga, espera os nomes', () async {
      enrichment.gate = Completer();
      cards.add([
        finalRound(const ['carol', 'bia', 'tati', 'gabi']),
      ]);

      expect((await _settled(container)).hasValue, isFalse);
    });
  });

  test('duelo não paga leitura extra de equipes', () async {
    final enrichment = _FakeEnrichment();

    await _settled(_container(enrichment: enrichment));

    expect(enrichment.requested, isEmpty);
  });

  group('podiumAwardsFrom', () {
    const on = VotingConfig(enabled: true);

    VotingStandings standings({
      VotingPhase phase = VotingPhase.announced,
      String label = '',
      List<String> winners = const ['Dani Farias'],
    }) => VotingStandings(
      tournamentId: 't1',
      categoryId: 'c',
      phase: phase,
      awardLabel: label,
      winners: [
        for (final name in winners) VotingLeader(uid: name, name: name, pct: 1),
      ],
    );

    PodiumAwardView? awardOf(
      VotingStandings result, {
      VotingConfig? config = on,
    }) => podiumAwardsFrom(config: config, standings: {'c': result})['c'];

    test('só resultado anunciado, com vencedor e torneio com votação', () {
      expect(awardOf(standings(phase: VotingPhase.open)), isNull);
      expect(awardOf(standings(phase: VotingPhase.closed)), isNull);
      expect(awardOf(standings(winners: const [])), isNull);
      expect(awardOf(standings(), config: null), isNull);
    });

    test('votação desligada depois do anúncio mantém o resultado', () {
      expect(
        awardOf(standings(), config: const VotingConfig(enabled: false)),
        isNotNull,
      );
    });

    test('a legenda concorda com o prêmio e não chuta gênero', () {
      String caption(String label, [List<String> winners = const ['A']]) =>
          awardOf(standings(label: label, winners: winners))!.caption;

      expect(
        caption('Melhor jogador da competição'),
        'Melhor jogador, eleito por votação',
      );
      expect(caption('Craque da Areia'), 'Craque da Areia, por votação');
      expect(caption(''), 'Destaque da categoria, por votação');
      expect(
        caption('Melhor jogadora', ['Ana', 'Bia']),
        'Melhor jogadora, por votação',
      );
    });
  });
}
