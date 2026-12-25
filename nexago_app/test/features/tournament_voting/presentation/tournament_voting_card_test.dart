import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_providers.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting_repository.dart';
import 'package:nexago_app/features/tournament_voting/presentation/widgets/tournament_voting_card.dart';
import 'package:nexago_app/features/tournament_voting/presentation/widgets/tournament_voting_card_parts.dart';

const _tid = 't1';

/// O rótulo de seção é desenhado em caixa alta (mono, como no sorteio).
final _otherKicker = 'Vote também nas outras categorias'.toUpperCase();
const _viewer = 'me';

/// Ordem do torneio (a do mapa).
const _categoryNames = {
  'ini-m': 'Iniciante Masculino',
  'ini-f': 'Iniciante Feminino',
  'int-m': 'Intermediário Masculino',
  'open-f': 'Open Feminino',
  'canc': 'Cancelada',
};

class _FakeRepository implements TournamentVotingRepository {
  _FakeRepository({
    this.config,
    this.standings,
    this.ballots = const {},
    this.standingsError = false,
  });

  final VotingConfig? config;

  /// `null` = o stream nunca emite (carregando).
  final Map<String, VotingStandings>? standings;
  final Map<String, VotingBallot> ballots;
  final bool standingsError;

  @override
  Stream<VotingConfig?> watchConfig(String tournamentId) =>
      Stream.value(config);

  @override
  Stream<Map<String, VotingStandings>> watchStandings(String tournamentId) {
    if (standingsError) return Stream.error(StateError('permission-denied'));
    final s = standings;
    if (s == null) {
      return StreamController<Map<String, VotingStandings>>().stream;
    }
    return Stream.value(s);
  }

  @override
  Stream<VotingBallot?> watchBallot({
    required String tournamentId,
    required String categoryId,
    required String uid,
  }) =>
      Stream.value(ballots[categoryId]);

  @override
  Future<List<VotingAward>> fetchAwards(String uid) async => const [];
}

const _config = VotingConfig(
  enabled: true,
  awardName: 'Melhor jogador da competição',
);

VotingCandidate _cand(String uid, {String teamId = ''}) =>
    VotingCandidate(uid: uid, name: 'Atleta $uid', teamId: teamId);

VotingStandings _st(
  String categoryId,
  VotingPhase phase, {
  String awardLabel = 'Melhor jogador da competição',
  String prizeText = 'R\$ 200,00 + Medalha',
  List<VotingCandidate> candidates = const [],
  List<VotingLeader> leaders = const [],
  List<VotingLeader> winners = const [],
}) =>
    VotingStandings(
      tournamentId: _tid,
      categoryId: categoryId,
      phase: phase,
      awardLabel: awardLabel,
      prizeText: prizeText,
      candidates: candidates,
      leaders: leaders,
      winners: winners,
    );

const _leaders = [
  VotingLeader(uid: 'r', name: 'Rafael Moura', pct: 34),
  VotingLeader(uid: 'c', name: 'Caio Brandão', pct: 22),
  VotingLeader(uid: 'd', name: 'Diego Furtado', pct: 14),
  VotingLeader(uid: 't', name: 'Tiago Sena', pct: 9),
];

final _openCandidates = [
  _cand('r', teamId: 'A'),
  _cand('c', teamId: 'B'),
  _cand('d', teamId: 'C'),
  _cand('t', teamId: 'A'),
];

Future<void> _pump(
  WidgetTester tester,
  _FakeRepository repository, {
  String viewerUid = _viewer,
}) async {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: 10)),
              SliverToBoxAdapter(
                child: TournamentVotingCard(
                  tournamentId: _tid,
                  categoryNames: _categoryNames,
                ),
              ),
              SliverToBoxAdapter(child: Text('depois')),
            ],
          ),
        ),
      ),
      GoRoute(
        path: '/v/:tournamentId/:categoryId',
        name: AppRouteNames.tournamentVoting,
        builder: (_, state) => Scaffold(
          body: Text(
            'ROTA:votacao:${state.pathParameters['tournamentId']}:'
            '${state.pathParameters['categoryId']}',
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tournamentVotingRepositoryProvider.overrideWithValue(repository),
        votingUidProvider.overrideWith((ref) => viewerUid),
      ],
      child: MaterialApp.router(
        theme: AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Página do torneio idêntica à de hoje: nada desenhado, altura zero.
void _expectHidden(WidgetTester tester) {
  expect(find.byKey(const Key('tournament-voting-card')), findsNothing);
  // Sliver de altura zero fica "offstage" para o finder padrão.
  final card = find.byType(TournamentVotingCard, skipOffstage: false);
  expect(tester.getSize(card).height, 0);
  expect(find.text('depois'), findsOneWidget);
}

void main() {
  group('card oculto (página do torneio igual à de hoje)', () {
    testWidgets('torneio sem votação', (tester) async {
      await _pump(tester, _FakeRepository(standings: const {}));
      _expectHidden(tester);
    });

    testWidgets('votação desligada', (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: const VotingConfig(enabled: false),
          standings: {'ini-m': _st('ini-m', VotingPhase.open)},
        ),
      );
      _expectHidden(tester);
    });

    testWidgets('votação desligada depois: abertas e encerradas somem',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: const VotingConfig(enabled: false),
          standings: {
            'ini-m': _st('ini-m', VotingPhase.finalStretch),
            'int-m': _st('int-m', VotingPhase.closed),
          },
        ),
      );
      _expectHidden(tester);
    });

    testWidgets('todas as categorias em espera ou canceladas', (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'ini-m': _st('ini-m', VotingPhase.waiting),
            'canc': _st('canc', VotingPhase.cancelled),
          },
        ),
      );
      _expectHidden(tester);
    });

    testWidgets('carregando', (tester) async {
      await _pump(tester, _FakeRepository(config: _config));
      _expectHidden(tester);
    });

    testWidgets('erro no stream', (tester) async {
      await _pump(
        tester,
        _FakeRepository(config: _config, standingsError: true),
      );
      _expectHidden(tester);
    });
  });

  group('categoria em destaque', () {
    testWidgets('aberta: textos, top 3 e "Seu voto vale 3" para candidato',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'ini-m': _st(
              'ini-m',
              VotingPhase.open,
              candidates: [..._openCandidates, _cand(_viewer, teamId: 'Z')],
              leaders: _leaders,
            ),
          },
        ),
      );
      expect(find.byKey(const Key('tournament-voting-card')), findsOneWidget);
      expect(find.text('Votação aberta'), findsOneWidget);
      expect(find.text('Seu voto vale 3'), findsOneWidget);
      expect(find.text('Melhor jogador da competição'), findsOneWidget);
      expect(
        find.text(
          'Iniciante Masculino · vale R\$ 200,00 + Medalha',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('Rafael Moura'), findsOneWidget);
      expect(find.text('34%'), findsOneWidget);
      expect(find.text('Caio Brandão'), findsOneWidget);
      expect(find.text('Diego Furtado'), findsOneWidget);
      expect(find.text('14%'), findsOneWidget);
      expect(find.text('Tiago Sena'), findsNothing);
      expect(find.text('Votar agora'), findsOneWidget);
      expect(
        find.text(
          'Fecha quando a final da categoria terminar. '
          'O prêmio é entregue na premiação.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('quem não é candidato não vê "Seu voto vale 3"',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'ini-m': _st(
              'ini-m',
              VotingPhase.open,
              candidates: _openCandidates,
              leaders: _leaders,
            ),
          },
        ),
      );
      expect(find.text('Votação aberta'), findsOneWidget);
      expect(find.text('Seu voto vale 3'), findsNothing);
    });

    testWidgets('com voto contado, o botão vira "Ver meu voto"',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'ini-m':
                _st('ini-m', VotingPhase.open, candidates: _openCandidates),
          },
          ballots: const {'ini-m': VotingBallot(candidateUid: 'r', weight: 1)},
        ),
      );
      expect(find.text('Votar agora'), findsNothing);
      await tester.tap(find.text('Ver meu voto'));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:votacao:t1:ini-m'), findsOneWidget);
    });

    testWidgets('"Votar agora" abre a votação da categoria', (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'ini-m': _st(
              'ini-m',
              VotingPhase.open,
              candidates: _openCandidates,
              leaders: _leaders,
            ),
          },
        ),
      );
      await tester.tap(find.text('Votar agora'));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:votacao:t1:ini-m'), findsOneWidget);
    });

    testWidgets('a categoria do próprio atleta vem em destaque',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'ini-m':
                _st('ini-m', VotingPhase.open, candidates: _openCandidates),
            'open-f': _st(
              'open-f',
              VotingPhase.open,
              awardLabel: 'Melhor jogadora da competição',
              prizeText: 'R\$ 100,00 + Medalha',
              candidates: [_cand(_viewer)],
            ),
          },
        ),
      );
      expect(find.text('Melhor jogadora da competição'), findsOneWidget);
      expect(find.text('Seu voto vale 3'), findsOneWidget);
      await tester.tap(find.text('Votar agora'));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:votacao:t1:open-f'), findsOneWidget);
    });

    testWidgets('sem categoria própria, a primeira aberta na ordem do torneio',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'open-f': _st('open-f', VotingPhase.open),
            'ini-f': _st('ini-f', VotingPhase.open),
            'ini-m': _st('ini-m', VotingPhase.waiting),
          },
        ),
      );
      await tester.tap(find.text('Votar agora'));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:votacao:t1:ini-f'), findsOneWidget);
    });

    testWidgets('reta final: sem %, placar escondido', (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'ini-m': _st(
              'ini-m',
              VotingPhase.finalStretch,
              candidates: _openCandidates,
              // Mesmo que o doc ainda traga líderes, nada de placar.
              leaders: _leaders,
            ),
          },
        ),
      );
      expect(find.text('Reta final'), findsOneWidget);
      expect(find.text('Placar escondido'), findsOneWidget);
      expect(
        find.text(
          'A final já tem os dois finalistas. O resultado sai na premiação.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('%'), findsNothing);
      expect(find.text('Rafael Moura'), findsNothing);
      expect(find.text('Votar agora'), findsOneWidget);
    });
  });

  group('outras categorias', () {
    Map<String, VotingStandings> mixed() => {
          'ini-m': _st(
            'ini-m',
            VotingPhase.open,
            candidates: _openCandidates,
            leaders: _leaders,
          ),
          'ini-f': _st(
            'ini-f',
            VotingPhase.open,
            awardLabel: 'Melhor jogadora',
            candidates: [_cand('f1'), _cand('f2')],
          ),
          'open-f': _st(
            'open-f',
            VotingPhase.finalStretch,
            awardLabel: 'Melhor jogadora',
            prizeText: 'R\$ 100,00 + Medalha',
            candidates: [_cand('f3'), _cand('f4')],
          ),
          'int-m': _st('int-m', VotingPhase.waiting),
          'canc': _st('canc', VotingPhase.cancelled),
        };

    testWidgets('Votar, Você votou e Em breve; cancelada não aparece',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: mixed(),
          ballots: const {
            'open-f': VotingBallot(candidateUid: 'f3', weight: 1),
          },
        ),
      );
      expect(find.text(_otherKicker), findsOneWidget);
      expect(find.text('Iniciante Feminino'), findsOneWidget);
      expect(
        find.text('Melhor jogadora · R\$ 200,00 + Medalha'),
        findsOneWidget,
      );
      expect(find.text('Votar'), findsOneWidget);
      expect(find.text('Open Feminino'), findsOneWidget);
      expect(find.text('Você votou'), findsOneWidget);
      expect(find.text('Intermediário Masculino'), findsOneWidget);
      expect(find.text('Abre quando a chave for publicada'), findsOneWidget);
      expect(find.text('Em breve'), findsOneWidget);
      expect(find.text('Cancelada'), findsNothing);
    });

    testWidgets('voto pendente de celular ainda mostra "Votar"',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: mixed(),
          ballots: const {
            'open-f': VotingBallot(
              candidateUid: 'f3',
              weight: 1,
              pendingPhone: true,
            ),
          },
        ),
      );
      expect(find.text('Você votou'), findsNothing);
      expect(find.text('Votar'), findsNWidgets(2));
    });

    testWidgets('"Votar" abre a votação da categoria', (tester) async {
      await _pump(
        tester,
        _FakeRepository(config: _config, standings: mixed()),
      );
      await tester.tap(find.text('Iniciante Feminino'));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:votacao:t1:ini-f'), findsOneWidget);
    });

    testWidgets('"Em breve" não abre nada', (tester) async {
      await _pump(
        tester,
        _FakeRepository(config: _config, standings: mixed()),
      );
      await tester.tap(find.text('Intermediário Masculino'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ROTA:'), findsNothing);
    });

    testWidgets('anunciada: "Destaque eleito" com os nomes e leva ao resultado',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            ...mixed(),
            'int-m': _st(
              'int-m',
              VotingPhase.announced,
              winners: const [
                VotingLeader(uid: 'w1', name: 'Bruno Teles', pct: 30),
                VotingLeader(uid: 'w2', name: 'André Leal', pct: 30),
              ],
            ),
          },
        ),
      );
      expect(find.text('Destaque eleito'), findsOneWidget);
      expect(find.text('Bruno Teles e André Leal'), findsOneWidget);
      await tester.tap(find.text('Intermediário Masculino'));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:votacao:t1:int-m'), findsOneWidget);
    });

    testWidgets('anunciada sem votos: "Ninguém votou", ainda abre R1',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            ...mixed(),
            'int-m': _st('int-m', VotingPhase.announced),
          },
        ),
      );
      // Sem vencedor: a tag não promete um "Destaque eleito" que não existe.
      expect(find.text('Destaque eleito'), findsNothing);
      expect(find.text('Encerrada'), findsOneWidget);
      expect(find.text('Ninguém votou'), findsOneWidget);
      await tester.tap(find.text('Ninguém votou'));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:votacao:t1:int-m'), findsOneWidget);
    });

    testWidgets(
        'votação desligada depois do anúncio: o resultado anunciado continua',
        (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: const VotingConfig(
            enabled: false,
            awardName: 'Melhor jogador da competição',
          ),
          standings: {
            'ini-m': _st(
              'ini-m',
              VotingPhase.announced,
              winners: const [
                VotingLeader(uid: 'w1', name: 'Rafael Moura', pct: 40),
              ],
            ),
            'int-m':
                _st('int-m', VotingPhase.open, candidates: _openCandidates),
          },
        ),
      );
      expect(find.byKey(const Key('tournament-voting-card')), findsOneWidget);
      expect(find.text('Rafael Moura'), findsOneWidget);
      expect(find.text('Destaque eleito'), findsOneWidget);
      // A aberta exige a votação ligada.
      expect(find.text('Intermediário Masculino'), findsNothing);
      expect(find.text('Votar agora'), findsNothing);
    });

    testWidgets('só resultados: lista sem chamada para votar', (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          config: _config,
          standings: {
            'ini-m': _st(
              'ini-m',
              VotingPhase.announced,
              winners: const [
                VotingLeader(uid: 'w1', name: 'Rafael Moura', pct: 40),
              ],
            ),
            'int-m': _st('int-m', VotingPhase.waiting),
          },
        ),
      );
      expect(find.byKey(const Key('tournament-voting-card')), findsOneWidget);
      expect(find.text('Votar agora'), findsNothing);
      expect(find.text(_otherKicker), findsNothing);
      expect(find.text('Iniciante Masculino'), findsOneWidget);
      expect(find.text('Rafael Moura'), findsOneWidget);
      expect(find.text('Destaque eleito'), findsOneWidget);
    });
  });

  testWidgets('regra: texto do canvas e "Ver a regra" abre a explicação',
      (tester) async {
    await _pump(
      tester,
      _FakeRepository(
        config: _config,
        standings: {
          'ini-m': _st('ini-m', VotingPhase.open, candidates: _openCandidates),
        },
      ),
    );
    expect(
      find.text(
        'Quem joga na categoria vale 3 votos nela. O público vale 1. '
        'O voto é secreto.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Ver a regra'));
    await tester.pumpAndSettle();
    expect(find.text('Como funciona a votação'), findsOneWidget);
  });

  testWidgets('regra em letra grande num celular pequeno: rola, sem estourar',
      (tester) async {
    tester.view.physicalSize = const Size(320, 520);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showVotingRulesSheet(context),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    const last = 'O prêmio é entregue na premiação.';
    await tester.scrollUntilVisible(find.text(last), 200);
    expect(find.text(last), findsOneWidget);
  });
}
