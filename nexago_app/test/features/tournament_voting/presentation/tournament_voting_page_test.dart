import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_actions.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_providers.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting_repository.dart';
import 'package:nexago_app/features/tournament_voting/presentation/tournament_voting_page.dart';

const _tid = 't1';
const _cat = 'ini-m';
const _viewer = 'me';
const _phone = '+5562981234567';
const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

const _candidates = [
  VotingCandidate(
    uid: 'r',
    name: 'Rafael Moura',
    teamId: 'A',
    teamLabel: 'dupla com Tiago Sena',
  ),
  VotingCandidate(
    uid: 'c',
    name: 'Caio Brandão',
    teamId: 'B',
    teamLabel: 'dupla com Lucas Prado',
  ),
  VotingCandidate(uid: 'd', name: 'Diego Furtado', teamId: 'C'),
  VotingCandidate(uid: 't', name: 'Tiago Sena', teamId: 'A'),
  VotingCandidate(uid: _viewer, name: 'Bruno Teles', teamId: 'D'),
  VotingCandidate(uid: 'mate', name: 'André Leal', teamId: 'D'),
];

const _leaders = [
  VotingLeader(uid: 'r', name: 'Rafael Moura', pct: 34),
  VotingLeader(uid: 'c', name: 'Caio Brandão', pct: 22),
  VotingLeader(uid: 'd', name: 'Diego Furtado', pct: 14),
  VotingLeader(uid: 't', name: 'Tiago Sena', pct: 9),
];

VotingStandings _st(
  VotingPhase phase, {
  List<VotingLeader> leaders = _leaders,
  int? othersCount = 26,
  int? othersPct = 21,
  List<VotingLeader> winners = const [],
  bool sharedPrize = false,
  List<VotingFinalRow> finalRows = const [],
  int? athleteVoters,
  int? athleteTotal,
  int? publicVoters,
}) =>
    VotingStandings(
      tournamentId: _tid,
      categoryId: _cat,
      phase: phase,
      awardLabel: 'Melhor jogador da competição',
      prizeText: 'R\$ 200,00 + Medalha',
      candidateCount: 32,
      candidates: _candidates,
      leaders: phase == VotingPhase.open ? leaders : const [],
      othersCount: phase == VotingPhase.open ? othersCount : null,
      othersPct: phase == VotingPhase.open ? othersPct : null,
      winners: winners,
      sharedPrize: sharedPrize,
      finalRows: finalRows,
      athleteVoters: athleteVoters,
      athleteTotal: athleteTotal,
      publicVoters: publicVoters,
    );

class _FakeRepository implements TournamentVotingRepository {
  _FakeRepository({VotingStandings? standings, VotingBallot? ballot})
      : _standings = {if (standings != null) _cat: standings},
        _ballot = ballot;

  Map<String, VotingStandings> _standings;
  VotingBallot? _ballot;
  final _standingsCtrl =
      StreamController<Map<String, VotingStandings>>.broadcast();
  int ballotSubscriptions = 0;

  void emitStandings(VotingStandings s) {
    _standings = {_cat: s};
    _standingsCtrl.add(_standings);
  }

  void setBallot(VotingBallot? b) => _ballot = b;

  @override
  Stream<VotingConfig?> watchConfig(String tournamentId) => Stream.value(
        const VotingConfig(enabled: true, awardName: 'Melhor jogador'),
      );

  @override
  Stream<Map<String, VotingStandings>> watchStandings(
    String tournamentId,
  ) async* {
    yield _standings;
    yield* _standingsCtrl.stream;
  }

  @override
  Stream<VotingBallot?> watchBallot({
    required String tournamentId,
    required String categoryId,
    required String uid,
  }) {
    ballotSubscriptions++;
    return Stream.value(_ballot);
  }

  @override
  Future<List<VotingAward>> fetchAwards(String uid) async => const [];
}

class _FakeService implements TournamentVotingService {
  _FakeService([List<Object>? results]) : results = results ?? [];

  /// Um item por chamada: [CastVoteResult], erro, ou [Completer] (espera).
  final List<Object> results;
  final calls = <String>[];

  @override
  Future<CastVoteResult> castVote({
    required String tournamentId,
    required String categoryId,
    required String candidateUid,
  }) async {
    calls.add(candidateUid);
    final next = results.removeAt(0);
    if (next is Completer<CastVoteResult>) return next.future;
    if (next is CastVoteResult) return next;
    throw next;
  }
}

const _counted3 = CastVoteResult(status: CastVoteStatus.counted, weight: 3);
const _counted1 = CastVoteResult(status: CastVoteStatus.counted, weight: 1);
const _pending = CastVoteResult(status: CastVoteStatus.pendingPhone, weight: 1);

class _Harness {
  _Harness(this.repository, this.service);

  final _FakeRepository repository;
  final _FakeService service;
  int phoneSheets = 0;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  VotingStandings? standings,
  VotingBallot? ballot,
  _FakeService? service,
  String? phoneAnswer,
}) async {
  tester.view.physicalSize = const Size(430, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final harness = _Harness(
    _FakeRepository(standings: standings, ballot: ballot),
    service ?? _FakeService(),
  );

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            const TournamentVotingPage(tournamentId: _tid, categoryId: _cat),
      ),
      GoRoute(
        path: '/perfil',
        name: AppRouteNames.athleteProfile,
        builder: (_, state) => Scaffold(
          body: Text('PERFIL:${state.uri.queryParameters['userId']}'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tournamentVotingRepositoryProvider
            .overrideWithValue(harness.repository),
        tournamentVotingServiceProvider.overrideWithValue(harness.service),
        votingUidProvider.overrideWith((ref) => _viewer),
        votingCategoryNameProvider
            .overrideWith((ref, key) => 'Iniciante Masculino'),
        votingPhoneVerifierProvider.overrideWithValue((context) async {
          harness.phoneSheets++;
          return phoneAnswer;
        }),
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

Finder _rich(String text) => find.text(text, findRichText: true);

Finder _button(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    );

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<ButtonStyleButton>(_button(label).first).onPressed != null;

Future<void> _tapButton(WidgetTester tester, String label) async {
  await tester.ensureVisible(_button(label).first);
  await tester.tap(_button(label).first);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.text(name).first);
  await tester.tap(find.text(name).first);
  await tester.pumpAndSettle();
}

const _guardedRafael =
    'Seu voto em Rafael Moura está guardado e entra assim que o celular for '
    'confirmado.';

void main() {
  group('A2 · escolher', () {
    testWidgets('Vale 3, busca, você e o parceiro desabilitados', (
      tester,
    ) async {
      final h = await _pump(tester, standings: _st(VotingPhase.open));

      expect(find.text('INICIANTE MASCULINO'), findsOneWidget);
      expect(find.text('Melhor jogador da competição'), findsOneWidget);
      expect(find.text('Seu voto vale 3'), findsOneWidget);
      expect(
        find.text(
          'Você joga nesta categoria, então seu voto vale 3 aqui. '
          'Nas outras, vale 1.',
        ),
        findsOneWidget,
      );
      expect(find.text('34%'), findsOneWidget);
      expect(find.text('dupla com Tiago Sena'), findsOneWidget);

      expect(find.text('Bruno Teles · você'), findsOneWidget);
      expect(find.text('Não dá para votar em si mesmo'), findsOneWidget);
      expect(find.text('André Leal · seu parceiro'), findsOneWidget);
      expect(find.text('Não dá para votar no parceiro'), findsOneWidget);

      // Tocar em si mesmo não escolhe nada.
      await _choose(tester, 'Bruno Teles · você');
      expect(find.text('Confirmar voto'), findsOneWidget);
      expect(_enabled(tester, 'Confirmar voto'), isFalse);

      await _choose(tester, 'Rafael Moura');
      expect(find.text('Confirmar voto em Rafael Moura'), findsOneWidget);
      expect(_enabled(tester, 'Confirmar voto em Rafael Moura'), isTrue);
      expect(
        find.text('Voto secreto. Dá para trocar até a votação fechar.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'brandao');
      await tester.pumpAndSettle();
      expect(find.text('Caio Brandão'), findsOneWidget);
      expect(find.text('Diego Furtado'), findsNothing);
      expect(find.text('Bruno Teles · você'), findsNothing);

      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pumpAndSettle();
      expect(find.text('Nenhum atleta com esse nome.'), findsOneWidget);
      expect(h.service.calls, isEmpty);
    });

    testWidgets(
        'cabeçalho mostra o estado, a categoria, o prêmio e quantos concorrem',
        (tester) async {
      await _pump(tester, standings: _st(VotingPhase.open));

      expect(find.text('Votação do destaque'), findsOneWidget);
      expect(find.text('Votação aberta'), findsOneWidget);
      expect(_rich('R\$ 200,00 + Medalha · 32 atletas'), findsOneWidget);
    });

    testWidgets('quem não joga na categoria não vê o "Vale 3"', (
      tester,
    ) async {
      final standings = VotingStandings(
        tournamentId: _tid,
        categoryId: _cat,
        phase: VotingPhase.open,
        awardLabel: 'Melhor jogador da competição',
        candidates: _candidates.where((c) => c.uid != _viewer).toList(),
      );
      await _pump(tester, standings: standings);
      expect(find.text('Seu voto vale 3'), findsNothing);
    });

    testWidgets(
        'confirmar mostra "Voto registrado" na hora e reabre o listener '
        '(RD5)', (tester) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([_counted3]),
      );
      final subscriptionsBefore = h.repository.ballotSubscriptions;

      await _choose(tester, 'Rafael Moura');
      await _tapButton(tester, 'Confirmar voto em Rafael Moura');

      expect(h.service.calls, ['r']);
      expect(h.phoneSheets, 0);
      // O stream do voto ainda diz "sem voto": a tela não volta a escolher.
      expect(find.text('Voto registrado'), findsOneWidget);
      expect(
        _rich('Você votou em Rafael Moura. Seu voto valeu 3.'),
        findsOneWidget,
      );
      expect(
          h.repository.ballotSubscriptions, greaterThan(subscriptionsBefore));
    });

    testWidgets('o listener reaberto traz o mesmo voto: continua em A3', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([_counted3]),
      );
      // O servidor já gravou o voto: o stream reaberto devolve o mesmo.
      h.repository.setBallot(const VotingBallot(candidateUid: 'r', weight: 3));

      await _choose(tester, 'Rafael Moura');
      await _tapButton(tester, 'Confirmar voto em Rafael Moura');

      expect(tester.takeException(), isNull);
      expect(
        _rich('Você votou em Rafael Moura. Seu voto valeu 3.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'voto trocado em outro aparelho chega depois: vale o do servidor', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([_counted3]),
      );
      h.repository.setBallot(const VotingBallot(candidateUid: 'c', weight: 3));

      await _choose(tester, 'Rafael Moura');
      await _tapButton(tester, 'Confirmar voto em Rafael Moura');

      expect(
        _rich('Você votou em Caio Brandão. Seu voto valeu 3.'),
        findsOneWidget,
      );
      expect(
        _rich('Você votou em Rafael Moura. Seu voto valeu 3.'),
        findsNothing,
      );
    });

    testWidgets('o botão não dispara duas vezes com o voto em curso', (
      tester,
    ) async {
      final pending = Completer<CastVoteResult>();
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([pending]),
      );

      await _choose(tester, 'Rafael Moura');
      final label = 'Confirmar voto em Rafael Moura';
      await tester.ensureVisible(_button(label).first);
      await tester.tap(_button(label).first);
      await tester.pump();
      await tester.tap(_button(label).first, warnIfMissed: false);
      await tester.pump();

      expect(h.service.calls, hasLength(1));
      expect(_enabled(tester, label), isFalse);

      pending.complete(_counted3);
      await tester.pumpAndSettle();
      expect(find.text('Voto registrado'), findsOneWidget);
    });

    testWidgets('erro do servidor vira texto da votação, nunca o erro cru', (
      tester,
    ) async {
      await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([
          FirebaseFunctionsException(
            message: 'INTERNAL stack',
            code: 'failed-precondition',
            details: const {'reason': 'voting_closed'},
          ),
        ]),
      );
      await _choose(tester, 'Rafael Moura');
      await _tapButton(tester, 'Confirmar voto em Rafael Moura');

      expect(find.text('A votação já fechou.'), findsOneWidget);
      expect(find.textContaining('INTERNAL'), findsNothing);
      expect(find.text('Voto registrado'), findsNothing);
    });
  });

  group('A5 · celular (pending_phone)', () {
    testWidgets('com celular confirmado vota de novo no mesmo candidato', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([_pending, _counted1]),
        phoneAnswer: _phone,
      );
      await _choose(tester, 'Rafael Moura');
      await _tapButton(tester, 'Confirmar voto em Rafael Moura');

      expect(h.phoneSheets, 1);
      expect(h.service.calls, ['r', 'r']);
      expect(find.text('Voto registrado'), findsOneWidget);
      expect(
        _rich('Você votou em Rafael Moura. Seu voto valeu 1.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'sheet fechado sem celular → A5 com o voto guardado; reabrir e '
        'confirmar vota de novo', (tester) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([_pending, _pending]),
      );
      await _choose(tester, 'Rafael Moura');
      await _tapButton(tester, 'Confirmar voto em Rafael Moura');

      expect(h.phoneSheets, 1);
      expect(h.service.calls, ['r']);
      expect(find.text('Confirme seu celular'), findsOneWidget);
      expect(find.text('Falta um passo para votar'), findsOneWidget);
      expect(_rich(_guardedRafael), findsOneWidget);

      // Ainda pendente: tenta direto, abre o SMS e, sem celular, não chama de
      // novo.
      await _tapButton(tester, 'Confirmar celular');
      expect(h.phoneSheets, 2);
      expect(h.service.calls, ['r', 'r']);
      expect(_rich(_guardedRafael), findsOneWidget);
    });

    testWidgets('voto pendente vindo do servidor abre A5; confirmar vota', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        ballot: const VotingBallot(
          candidateUid: 'r',
          weight: 1,
          pendingPhone: true,
        ),
        service: _FakeService([_pending, _counted1]),
        phoneAnswer: _phone,
      );
      expect(_rich(_guardedRafael), findsOneWidget);

      await _tapButton(tester, 'Confirmar celular');
      expect(h.phoneSheets, 1);
      expect(h.service.calls, ['r', 'r']);
      expect(find.text('Voto registrado'), findsOneWidget);
    });

    testWidgets('celular já confirmado em outro lugar: conta sem novo SMS', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        ballot: const VotingBallot(
          candidateUid: 'r',
          weight: 1,
          pendingPhone: true,
        ),
        service: _FakeService([_counted1]),
        phoneAnswer: _phone,
      );
      await _tapButton(tester, 'Confirmar celular');
      expect(h.phoneSheets, 0);
      expect(h.service.calls, ['r']);
      expect(find.text('Voto registrado'), findsOneWidget);
    });

    testWidgets('promovido em outro lugar: o A5 local cede ao voto contado', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([_pending]),
      );
      // O servidor já tem o voto contado (confirmado no portal, por exemplo).
      h.repository.setBallot(const VotingBallot(candidateUid: 'r', weight: 1));
      await _choose(tester, 'Rafael Moura');
      await _tapButton(tester, 'Confirmar voto em Rafael Moura');

      expect(find.text('Confirme seu celular'), findsNothing);
      expect(find.text('Voto registrado'), findsOneWidget);
    });

    testWidgets('pendente de novo depois do celular: A5 com aviso, sem laço', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        service: _FakeService([_pending, _pending]),
        phoneAnswer: _phone,
      );
      await _choose(tester, 'Rafael Moura');
      await _tapButton(tester, 'Confirmar voto em Rafael Moura');

      expect(h.phoneSheets, 1);
      expect(h.service.calls, hasLength(2));
      expect(_rich(_guardedRafael), findsOneWidget);
      expect(find.text(votingPhoneRetryText), findsOneWidget);
    });
  });

  group('A3 · voto registrado', () {
    const ballot = VotingBallot(candidateUid: 'r', weight: 3);

    testWidgets('parcial, compartilhar o link e trocar o voto', (
      tester,
    ) async {
      final shared = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_shareChannel, (call) async {
        shared.add(call);
        return 'dev.fluttercommunity.plus/share/unavailable';
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_shareChannel, null),
      );

      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        ballot: ballot,
        service: _FakeService([_counted3]),
      );

      expect(find.text('Voto registrado'), findsOneWidget);
      expect(
        _rich('Você votou em Rafael Moura. Seu voto valeu 3.'),
        findsOneWidget,
      );
      expect(find.text('PARCIAL AGORA'), findsOneWidget);
      expect(find.text('Votação aberta'), findsOneWidget);
      expect(find.text('Outros 26'), findsOneWidget);
      expect(find.text('21%'), findsOneWidget);
      expect(
        find.text(
          'Em % dos pontos. O placar some quando os dois finalistas '
          'estiverem definidos.',
        ),
        findsOneWidget,
      );
      expect(find.text('Chame a torcida'), findsOneWidget);
      expect(
        find.text('Fecha quando a final da categoria terminar.'),
        findsOneWidget,
      );

      await _tapButton(tester, 'Compartilhar link');
      expect(shared, hasLength(1));
      expect(shared.single.method, 'shareUri');
      expect(
        (shared.single.arguments as Map)['uri'],
        'https://atleta.nexago.com.br/votacao/t1/ini-m',
      );

      await _tapButton(tester, 'Trocar meu voto');
      // A escolha volta com o voto atual marcado: nada a confirmar ainda.
      expect(find.text('Voto registrado'), findsNothing);
      expect(_enabled(tester, 'Trocar meu voto'), isFalse);

      await _choose(tester, 'Caio Brandão');
      await _tapButton(tester, 'Confirmar voto em Caio Brandão');
      expect(h.service.calls, ['c']);
      expect(
        _rich('Você votou em Caio Brandão. Seu voto valeu 3.'),
        findsOneWidget,
      );
    });

    testWidgets('fase vira reta final com A3 aberta: o % some ao vivo', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.open),
        ballot: ballot,
      );
      expect(find.text('34%'), findsOneWidget);
      expect(find.text('Voto registrado'), findsOneWidget);

      h.repository.emitStandings(_st(VotingPhase.finalStretch));
      await tester.pumpAndSettle();

      expect(find.textContaining('%'), findsNothing);
      expect(find.text('Placar escondido'), findsOneWidget);
      expect(find.text('Seu voto'), findsOneWidget);
    });
  });

  group('A4 · reta final', () {
    testWidgets('sem %, com o voto atual marcado e trocável', (tester) async {
      final h = await _pump(
        tester,
        standings: _st(VotingPhase.finalStretch),
        ballot: const VotingBallot(candidateUid: 'r', weight: 3),
        service: _FakeService([_counted3]),
      );

      expect(find.textContaining('%'), findsNothing);
      expect(find.text('Placar escondido'), findsOneWidget);
      expect(
        find.text(
          'A final já tem os dois finalistas. O resultado sai na premiação.',
        ),
        findsOneWidget,
      );
      expect(find.text('AINDA DÁ PARA VOTAR'), findsOneWidget);
      expect(find.text('Reta final'), findsOneWidget);
      expect(find.text('Seu voto'), findsOneWidget);
      expect(find.textContaining('Você joga nesta categoria'), findsNothing);
      expect(_enabled(tester, 'Trocar meu voto'), isFalse);
      expect(find.text('A votação fecha no fim da final.'), findsOneWidget);

      await _choose(tester, 'Caio Brandão');
      // A seleção nova fica marcada e o voto atual continua indicado.
      expect(find.text('Seu voto'), findsOneWidget);
      await _tapButton(tester, 'Confirmar voto em Caio Brandão');
      expect(h.service.calls, ['c']);
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets('sem voto ainda dá para votar', (tester) async {
      await _pump(tester, standings: _st(VotingPhase.finalStretch));
      expect(find.text('Seu voto'), findsNothing);
      expect(_enabled(tester, 'Confirmar voto'), isFalse);
      await _choose(tester, 'Diego Furtado');
      expect(_enabled(tester, 'Confirmar voto em Diego Furtado'), isTrue);
    });

    testWidgets('voto em quem virou parceiro não fica pré-selecionado', (
      tester,
    ) async {
      await _pump(
        tester,
        standings: _st(VotingPhase.finalStretch),
        ballot: const VotingBallot(candidateUid: 'mate', weight: 3),
      );
      expect(find.text('Seu voto'), findsNothing);
      expect(find.text('Confirmar voto'), findsOneWidget);
      expect(_enabled(tester, 'Confirmar voto'), isFalse);
    });
  });

  group('R1 · resultado', () {
    const finalRows = [
      VotingFinalRow(uid: 'r', name: 'Rafael Moura', pct: 36),
      VotingFinalRow(uid: 'c', name: 'Caio Brandão', pct: 27),
      VotingFinalRow(uid: 'd', name: 'Diego Furtado', pct: 13),
      VotingFinalRow(uid: '', name: 'Outros 29', pct: 24),
    ];

    testWidgets('vencedor, como ficou, meu voto, como foi decidido e perfil',
        (tester) async {
      await _pump(
        tester,
        standings: _st(
          VotingPhase.announced,
          winners: const [
            VotingLeader(
              uid: 'r',
              name: 'Rafael Moura',
              pct: 36,
              teamLabel: 'dupla com Tiago Sena',
            ),
          ],
          finalRows: finalRows,
          athleteVoters: 27,
          athleteTotal: 32,
          publicVoters: 86,
        ),
        ballot: const VotingBallot(candidateUid: 'r', weight: 3),
      );

      expect(find.text('Resultado da votação'), findsOneWidget);
      expect(find.text('MELHOR JOGADOR DA COMPETIÇÃO'), findsOneWidget);
      expect(find.text('Rafael Moura'), findsWidgets);
      expect(
        find.text('Iniciante Masculino · dupla com Tiago Sena'),
        findsOneWidget,
      );
      expect(find.text('R\$ 200,00 + Medalha'), findsOneWidget);
      expect(find.text('36% dos pontos'), findsOneWidget);
      expect(find.text('Prêmio dividido'), findsNothing);
      expect(find.text('COMO FICOU'), findsOneWidget);
      expect(find.text('Outros 29'), findsOneWidget);
      expect(_rich('Seu voto foi em Rafael Moura e valeu 3.'), findsOneWidget);
      expect(find.text('Como foi decidido'), findsOneWidget);
      expect(
        find.text(
          'Votaram 27 dos 32 atletas da categoria (cada voto vale 3) e 86 '
          'pessoas do público (cada voto vale 1). A votação fechou.',
        ),
        findsOneWidget,
      );

      await _tapButton(tester, 'Ver o perfil de Rafael');
      expect(find.text('PERFIL:r'), findsOneWidget);
    });

    testWidgets('prêmio dividido: todos os nomes e o selo, sem perfil', (
      tester,
    ) async {
      await _pump(
        tester,
        standings: _st(
          VotingPhase.announced,
          winners: const [
            VotingLeader(uid: 'r', name: 'Rafael Moura', pct: 30),
            VotingLeader(uid: 'c', name: 'Caio Brandão', pct: 30),
          ],
          sharedPrize: true,
          finalRows: finalRows,
        ),
      );
      expect(find.text('Rafael Moura e Caio Brandão'), findsOneWidget);
      expect(find.text('Prêmio dividido'), findsOneWidget);
      expect(find.textContaining('Ver o perfil'), findsNothing);
      // Sem voto do visitante, nenhuma linha de "Seu voto".
      expect(find.textContaining('Seu voto foi em', findRichText: true),
          findsNothing);
    });

    testWidgets('ninguém votou: sem bloco de vencedor', (tester) async {
      await _pump(tester, standings: _st(VotingPhase.announced));
      expect(find.text('Ninguém votou nesta categoria'), findsOneWidget);
      expect(find.text('COMO FICOU'), findsNothing);
      expect(find.textContaining('dos pontos'), findsNothing);
      expect(find.textContaining('Ver o perfil'), findsNothing);
    });

    testWidgets('voto pendente não conta em "Seu voto foi em"', (
      tester,
    ) async {
      await _pump(
        tester,
        standings: _st(
          VotingPhase.announced,
          winners: const [
            VotingLeader(uid: 'r', name: 'Rafael Moura', pct: 36)
          ],
          finalRows: finalRows,
        ),
        ballot: const VotingBallot(
          candidateUid: 'r',
          weight: 1,
          pendingPhone: true,
        ),
      );
      expect(find.textContaining('Seu voto foi em', findRichText: true),
          findsNothing);
    });
  });

  group('outros estados', () {
    testWidgets('sem votação na categoria: indisponível', (tester) async {
      await _pump(tester);
      expect(find.text('Esta votação não está disponível'), findsOneWidget);
    });

    testWidgets('encerrada aguardando o anúncio mostra o voto que contou', (
      tester,
    ) async {
      await _pump(
        tester,
        standings: _st(VotingPhase.closed),
        ballot: const VotingBallot(candidateUid: 'r', weight: 3),
      );
      expect(find.text('Votação encerrada'), findsOneWidget);
      expect(
        find.text('A votação fechou. O resultado sai na premiação.'),
        findsOneWidget,
      );
      expect(_rich('Seu voto foi em Rafael Moura e valeu 3.'), findsOneWidget);
    });
  });
}
