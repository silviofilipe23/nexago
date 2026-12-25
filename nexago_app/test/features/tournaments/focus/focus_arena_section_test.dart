import 'dart:async';
import 'dart:io';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/tournaments/data/followed_matches_repository.dart';
import 'package:nexago_app/features/tournaments/domain/followed_match.dart';
import 'package:nexago_app/features/tournaments/domain/followed_matches_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_live_stream.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_primary_action.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/sections/focus_arena_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_arena_live_card.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_arena_queue_strip.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_match_live_badge.dart';

import 'focus_passe_arena_fixtures.dart';
import 'focus_passe_fixtures.dart';

const _pill = FocusPrimaryAction.defaultButtonKey;

Finder _live(String id) => find.byKey(ValueKey('focus-arena-live-$id'));
Finder _next(String id) => find.byKey(ValueKey('focus-arena-next-$id'));
Finder _dot(int i) => find.byKey(ValueKey('focus-arena-dot-$i'));

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Widget _alone(Stream<List<TournamentMatchCardViewModel>> cards) =>
    ProviderScope(
      overrides: [
        tournamentMatchCardsProvider('t1').overrideWith((ref) => cards),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: FocusArenaSection(
            tournament: arenaTournament(),
            athleteTeamIds: const {},
          ),
        ),
      ),
    );

class _FakeFollows implements FollowedMatchesRepository {
  final followed = <String>[];

  @override
  Stream<List<FollowedMatch>> watch(String uid) => Stream.value(const []);

  @override
  Future<void> follow({
    required String uid,
    required TournamentMatch match,
  }) async => followed.add('$uid:${match.id}');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _VideoProbe extends StatefulWidget {
  const _VideoProbe(this.log);

  final List<String> log;

  @override
  State<_VideoProbe> createState() => _VideoProbeState();
}

class _VideoProbeState extends State<_VideoProbe> {
  @override
  void initState() {
    super.initState();
    widget.log.add('abre');
  }

  @override
  void dispose() {
    widget.log.add('fecha');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: 200);
}

void main() {
  // Com as fontes de verdade: a de teste é quadrada, e "cabe numa linha" ou "não
  // estoura" medido nela não diz nada sobre o aparelho.
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    for (final (family, file) in const [
      ('Sora', 'Sora/Sora-Variable'),
      ('JetBrains Mono', 'JetBrainsMono/JetBrainsMono-ExtraBold'),
    ]) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  testWidgets('o sino segue de verdade; o toque no cartão e na fita abre a '
      'partida', (tester) async {
    final follows = _FakeFollows();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: FocusArenaSection(
              tournament: arenaTournament(),
              athleteTeamIds: const {},
            ),
          ),
        ),
        GoRoute(
          path: '/partida/:matchId',
          name: AppRouteNames.athleteMatchDetail,
          builder: (_, state) =>
              Text('partida ${state.pathParameters['matchId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => Stream.value(MockUser(uid: 'u1'))),
          followedMatchesRepositoryProvider.overrideWithValue(follows),
          tournamentMatchCardsProvider('t1').overrideWith(
            (ref) => Stream.value([liveCourt1, arenaMatch('s15', court: '1')]),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await _settle(tester);

    await tester.tap(find.text('Seguir'));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: _next('s15'),
        matching: find.byTooltip('Seguir partida'),
      ),
    );
    await _settle(tester);
    // O sino não vaza o toque para o cartão.
    expect(follows.followed, ['u1:q1', 'u1:s15']);
    expect(find.textContaining('partida '), findsNothing);

    await tester.tap(find.text('Feminino B'));
    await _settle(tester);
    expect(find.text('partida q1'), findsOneWidget);
    router.pop();
    await _settle(tester);

    await tester.tap(find.textContaining('Bruno'));
    await _settle(tester);
    expect(find.text('partida s15'), findsOneWidget);
  });

  group('ao vivo', () {
    testWidgets('três quadras: título, câmera primeiro e pontos', (
      tester,
    ) async {
      await pumpPasse(
        tester,
        arenaApp([
          liveCourt1,
          liveCentral,
          liveCourt4,
          ...arenaQueue(),
        ], stream: arenaStream),
      );

      expect(find.text('3 quadras ao vivo'), findsOneWidget);
      expect(tester.getTopLeft(_live('central')).dx, 20);
      expect(find.text('Misto A'), findsOneWidget);
      expect(find.text(' · 2º set'), findsOneWidget);
      expect(find.text('Assistir'), findsOneWidget);
      // A ponta da próxima aparece na tela.
      expect(tester.getTopLeft(_live('q1')).dx, lessThan(390));
      expect(tester.getSize(_dot(0)).width, greaterThan(20));

      await tester.fling(
        find.text('Quadra Central'),
        const Offset(-250, 0),
        900,
      );
      await _settle(tester);
      expect(tester.getTopLeft(_live('q1')).dx, moreOrLessEquals(20));
      expect(
        tester.getSize(_dot(1)).width,
        greaterThan(tester.getSize(_dot(0)).width),
      );
    });

    testWidgets('uma quadra só ocupa a largura, sem indicador', (tester) async {
      await pumpPasse(tester, arenaApp([liveCourt1, ...arenaQueue()]));

      expect(find.text('1 quadra ao vivo'), findsOneWidget);
      expect(tester.getSize(_live('q1')).width, 350);
      expect(_dot(0), findsNothing);
      expect(find.text('Assistir'), findsNothing);
      // O botão escrito do cartão e o da fita do atleta.
      expect(find.text('Seguir'), findsNWidgets(2));
    });

    testWidgets('o leitor de tela ouve a partida inteira e os botões à parte', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpPasse(tester, arenaApp([liveCentral], stream: arenaStream));

      expect(
        tester.getSemantics(find.byType(FocusArenaLiveCard)),
        isSemantics(
          label:
              'Quadra Central, ao vivo. Misto A. '
              'Duda & Theo contra Mel & Raul. '
              'Placar: 1 a 0, 2º set 7 a 5. Ver partida',
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(
        find.bySemanticsLabel('Assistir a transmissão, Quadra Central'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Seguir partida. Quadra Central'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('a partida do atleta vem com a dupla dele em cima', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final card = arenaMatch(
        'me',
        a: const ['Rafa', 'Leo'],
        b: const ['Lucas', 'Caio'],
        status: 'In Progress',
        court: '3',
        sets: const [(11, 14)],
      );
      await pumpPasse(
        tester,
        arenaApp([card], myTeams: {'cat': card.match.teamBId}),
      );

      expect(
        tester.getSemantics(find.byType(FocusArenaLiveCard)).label,
        contains(
          'Sua partida. Masculino C. Lucas & Caio contra Rafa & Leo. '
          'Placar: 0 a 0, 1º set 14 a 11',
        ),
      );
      semantics.dispose();
    });
  });

  group('transmissão', () {
    testWidgets('"Assistir" abre o player na seção e "Fechar vídeo" fecha', (
      tester,
    ) async {
      await pumpPasse(
        tester,
        arenaApp([liveCentral, liveCourt1], stream: arenaStream),
      );
      expect(find.byKey(arenaVideoKey), findsNothing);

      await tester.tap(find.text('Assistir'));
      await _settle(tester);
      expect(find.byKey(arenaVideoKey), findsOneWidget);
      expect(find.text('vídeo autoplay'), findsOneWidget);
      expect(find.text('Abrir no YouTube'), findsOneWidget);

      await tester.tap(find.text('Fechar vídeo'));
      await _settle(tester);
      expect(find.byKey(arenaVideoKey), findsNothing);
      expect(find.text('Assistir'), findsOneWidget);
    });

    testWidgets('sem jogo na quadra da câmera o player já fica aberto', (
      tester,
    ) async {
      await pumpPasse(tester, arenaApp([liveCourt1], stream: arenaStream));

      expect(find.byKey(arenaVideoKey), findsOneWidget);
      expect(find.text('vídeo'), findsOneWidget);
      expect(find.text('Assistir'), findsNothing);
    });

    testWidgets('live do torneio inteiro: player aberto, sem "Assistir"', (
      tester,
    ) async {
      await pumpPasse(
        tester,
        arenaApp([
          liveCentral,
        ], stream: const TournamentLiveStream(videoId: 'dQw4w9WgXcQ')),
      );

      expect(find.byKey(arenaVideoKey), findsOneWidget);
      expect(find.text('Assistir'), findsNothing);
    });
  });

  group('transmissão e o resto do Focus', () {
    testWidgets('sem jogo em quadra, o título é da arena', (tester) async {
      await pumpPasse(tester, arenaApp(arenaQueue(), stream: arenaStream));

      expect(find.text('Arena ao vivo'), findsOneWidget);
      expect(find.text('Nenhum jogo agora'), findsNothing);
      expect(
        tester
            .getTopLeft(find.text('Nenhuma partida em quadra neste momento.'))
            .dy,
        greaterThan(tester.getBottomLeft(find.byKey(arenaVideoKey)).dy),
      );
    });

    // Trocar de aba nunca desmontou o player: a casca guarda as seções vivas,
    // e a volta não recomeça o vídeo nem cria outro.
    testWidgets('trocar de aba com o vídeo aberto mantém o MESMO player', (
      tester,
    ) async {
      final log = <String>[];
      await pumpPasse(
        tester,
        arenaApp(
          [liveCentral, ...arenaQueue()],
          stream: arenaStream,
          video: (_) => _VideoProbe(log),
        ),
      );
      await tester.tap(find.text('Assistir'));
      await _settle(tester);
      expect(log, ['abre']);

      await tester.tap(find.byKey(const ValueKey('focus-dock-agora')));
      await _settle(tester);
      expect(find.byType(_VideoProbe), findsNothing);
      expect(find.byType(_VideoProbe, skipOffstage: false), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('focus-dock-arena')));
      await _settle(tester);
      expect(find.byType(_VideoProbe), findsOneWidget);
      expect(log, ['abre']);

      await tester.tap(find.text('Fechar vídeo'));
      await _settle(tester);
      expect(log, ['abre', 'fecha']);
    });
  });

  testWidgets(
    'tela larga: coluna de leitura do app; aninhada, sem folga extra',
    (tester) async {
      await pumpPasse(
        tester,
        arenaApp([liveCourt1]),
        size: const Size(1000, 1100),
      );
      expect(
        tester.getSize(_live('q1')).width,
        NexaBreakpoints.readableContentWidth - 40,
      );

      await tester.pumpWidget(const SizedBox());
      await pumpPasse(
        tester,
        Center(child: SizedBox(width: 560, child: arenaApp([liveCourt1]))),
        size: const Size(1000, 1100),
      );
      expect(tester.getSize(_live('q1')).width, 520);
    },
  );

  group('a seguir', () {
    testWidgets('a do atleta é a fita dele; as outras, compactas', (
      tester,
    ) async {
      await pumpPasse(tester, arenaApp(arenaQueue()));

      final mine = tester.widget<FocusArenaQueueStrip>(
        find.descendant(
          of: _next('mine'),
          matching: find.byType(FocusArenaQueueStrip),
        ),
      );
      expect(mine.highlighted, isTrue);
      expect(find.text('Você × Rafa\u00A0&\u00A0Leo'), findsOneWidget);
      expect(find.text('Quadra 3 · Jogo 14'), findsOneWidget);
      expect(find.text('Quadra 1 · Jogo 15 · Masculino C'), findsOneWidget);
      expect(find.text('Feminino B'), findsOneWidget);
    });

    testWidgets('só a próxima do atleta é laranja', (tester) async {
      await pumpPasse(
        tester,
        arenaApp([
          passeMatch('m1', at: DateTime.now(), court: '3'),
          passeMatch('m2', number: 20, court: '3'),
        ]),
      );

      final strips = tester.widgetList<FocusArenaQueueStrip>(
        find.byType(FocusArenaQueueStrip),
      );
      expect(strips.map((s) => s.highlighted), [true, false]);
      expect(strips.map((s) => s.isMine), [true, true]);
    });

    testWidgets('sino: seguindo muda o rótulo e o anúncio', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPasse(
        tester,
        arenaApp(arenaQueue(), following: {'mine', 's15'}),
      );

      // Na fita do atleta o rótulo sai para o confronto caber numa linha.
      const label = 'Seguindo, toque para deixar de seguir';
      expect(find.text('Seguindo'), findsNothing);
      expect(find.byTooltip(label), findsOneWidget);
      expect(
        tester.getSize(find.bySemanticsLabel('$label. Quadra 3, Jogo 14')),
        const Size(48, 48),
      );
      expect(
        tester.getSize(find.text('Você × Rafa\u00A0&\u00A0Leo')).height,
        lessThan(24),
      );
      expect(find.byTooltip('Deixar de seguir'), findsOneWidget);
      expect(find.byTooltip('Seguir partida'), findsOneWidget);
      final bell = find.bySemanticsLabel(
        'Deixar de seguir. Quadra 1, Jogo 15, Masculino C',
      );
      expect(tester.getSize(bell).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(bell).width, greaterThanOrEqualTo(48));
      semantics.dispose();
    });

    testWidgets('sem horário, sem quadra e com lado a definir', (tester) async {
      await pumpPasse(
        tester,
        arenaApp([
          arenaMatch(
            'f',
            a: const [],
            aDescription: 'Vencedor do jogo 12',
            matchType: 'Final',
            poolId: '',
            number: 30,
          ),
        ]),
      );

      expect(find.text('A\ndefinir'), findsOneWidget);
      expect(
        find.text('Vencedor do jogo 12 × Téo\u00A0&\u00A0Guga'),
        findsOneWidget,
      );
      expect(
        find.text('Quadra a definir · Jogo 30 · Masculino C · Final'),
        findsOneWidget,
      );
    });
  });

  group('estados', () {
    testWidgets('nada em quadra, com fila', (tester) async {
      await pumpPasse(tester, arenaApp(arenaQueue()));
      expect(find.text('Nenhum jogo agora'), findsOneWidget);
      expect(
        find.text('Nenhuma partida em quadra neste momento.'),
        findsOneWidget,
      );
      expect(find.byType(FocusArenaQueueStrip), findsNWidgets(3));
    });

    testWidgets('em quadra, sem fila', (tester) async {
      await pumpPasse(tester, arenaApp([liveCourt1]));
      expect(find.text('Nenhuma partida na fila para hoje.'), findsOneWidget);
    });

    testWidgets('arena vazia explica em vez de mostrar lista em branco', (
      tester,
    ) async {
      await pumpPasse(tester, arenaApp(const [], myTeams: const {}));
      expect(find.textContaining('Nada em quadra e nada na'), findsOneWidget);
      expect(find.text('A seguir'), findsNothing);
      expect(find.byKey(_pill), findsNothing);
    });

    testWidgets('carregando e erro', (tester) async {
      final cards = StreamController<List<TournamentMatchCardViewModel>>();
      addTearDown(cards.close);
      await tester.pumpWidget(_alone(cards.stream));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      cards.addError(Exception('sem rede'));
      await tester.pump();
      await tester.pump();
      expect(
        find.text('Não foi possível carregar o que está acontecendo na arena.'),
        findsOneWidget,
      );
    });
  });

  group('pílula', () {
    testWidgets('leva à quadra da próxima partida do atleta', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPasse(tester, arenaApp(arenaQueue()));
      expect(
        tester.getSemantics(find.byKey(_pill)),
        isSemantics(label: 'Como chegar na quadra 3', isButton: true),
      );
      semantics.dispose();
    });

    testWidgets('sem quadra marcada, ou sem partida do atleta, não existe', (
      tester,
    ) async {
      await pumpPasse(tester, arenaApp([passeMatch('mine')]));
      expect(find.byKey(_pill), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await pumpPasse(
        tester,
        arenaApp([liveCourt1, arenaMatch('s', court: '1')], myTeams: const {}),
      );
      expect(find.byType(FocusArenaLiveCard), findsOneWidget);
      expect(find.byType(FocusArenaQueueStrip), findsOneWidget);
      expect(find.byKey(_pill), findsNothing);
    });
  });

  testWidgets('rodada King of the Court: fase no lugar do placar de duplas', (
    tester,
  ) async {
    await pumpPasse(
      tester,
      arenaApp([
        arenaMatch(
          'k',
          a: const [],
          b: const [],
          matchType: 'koc_round',
          number: 3,
          court: '2',
          status: 'In Progress',
        ),
      ]),
    );
    expect(find.text('Classificatória · Rodada 3'), findsOneWidget);
    expect(find.text('A definir'), findsNothing);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('320 px com nomes longos, texto em ${scale}x', (tester) async {
      const a = ['Maria Eduarda', 'Ana Carolina'];
      const b = ['Fernanda Beatriz', 'Júlia Gabriela'];
      await pumpPasse(
        tester,
        arenaApp(
          [
            for (var i = 0; i < 12; i++)
              arenaMatch(
                'l$i',
                a: a,
                b: b,
                status: 'In Progress',
                court: 'Quadra Central Patrocinador $i',
                courtId: i == 0 ? 'central' : 'q$i',
                sets: const [(21, 19), (17, 21), (11, 13)],
              ),
            passeMatch('mine', mine: a, rival: b, at: DateTime.now()),
            arenaMatch('s1', a: a, b: b, number: 120),
            arenaMatch('s2', a: const [], b: b, poolId: '', matchType: 'WB'),
          ],
          stream: arenaStream,
          textScale: scale,
        ),
        size: const Size(320, 640),
      );
      expect(find.text('12 quadras ao vivo'), findsOneWidget);
      // Duas linhas no tamanho pedido pelo sistema, com o selo no topo.
      final court = find.text('Quadra Central Patrocinador 0');
      expect(
        tester.getRect(court).height,
        moreOrLessEquals(2 * 18 * 1.25 * scale, epsilon: 1.5),
      );
      expect(
        tester.getTopLeft(find.byType(TournamentMatchCardLiveDot).first).dy,
        lessThan(tester.getTopLeft(court).dy + 24),
      );
      for (var i = 0; i < 4; i++) {
        await tester.dragFrom(const Offset(160, 160), const Offset(0, -900));
        await _settle(tester);
      }
      expect(tester.takeException(), isNull);
      // A última fita termina acima da pílula e do dock.
      expect(tester.getBottomLeft(_next('s2')).dy, lessThan(640 - 34 - 72));
    });
  }
}
