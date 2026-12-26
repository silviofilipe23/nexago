import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_day_progress.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_header.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_live_pass.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_next_pass.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_pass.dart';

import 'focus_passe_fixtures.dart';

const _pill = Key('focus-primary-action');
const _story = Key('focus-share-campaign-story');
const _tall = Size(390, 2600);
const _otherOffer = TournamentCategoryOffer(
  id: 'outra',
  name: 'Misto B',
  entryFee: 90,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    // Com a fonte de teste (todo glifo quadrado) as larguras do passe do
    // chamado não dizem nada sobre o aparelho.
    await (FontLoader(
      'Sora',
    )..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'))).load();
  });

  final now = DateTime.now();
  final called = passeMatch(
    'n',
    at: now,
    startedAt: now,
    court: 'Quadra 3',
    queue: 'on_court',
    status: 'In Progress',
  );
  TournamentMatchCardViewModel liveOf({
    String poolId = 'B',
    String? matchType,
    String checkIn = '',
  }) => passeMatch(
    'n',
    poolId: poolId,
    matchType: matchType,
    checkIn: checkIn,
    at: now,
    startedAt: now,
    court: 'Quadra 3',
    status: 'In Progress',
    sets: const [(21, 18), (14, 11)],
    currentSet: 1,
    serving: myTeam,
  );
  final lostKnockout = passeMatch(
    'k',
    poolId: '',
    round: 1,
    status: 'Completed',
    won: false,
    sets: const [(15, 21), (12, 21)],
    at: now.subtract(const Duration(minutes: 30)),
    endedAt: now,
  );
  Finder deckTab(String id) =>
      find.byKey(ValueKey('focus-deck-$id'), skipOffstage: false);

  group('eliminado com jogo ainda marcado', () {
    testWidgets('story na pílula e o jogo como aba do baralho', (tester) async {
      await pumpPasse(
        tester,
        passeApp([
          ...passePast(),
          lostKnockout,
          passeMatch(
            'resta',
            poolId: '',
            round: 2,
            rival: const ['Nando', 'Beto'],
            at: now.add(const Duration(minutes: 1)),
            court: 'Quadra 5',
          ),
        ]),
        size: _tall,
      );
      expect(find.text('Sua dupla foi eliminada'), findsOneWidget);
      expect(find.byKey(_story), findsOneWidget);
      expect(find.byKey(_pill), findsNothing);
      expect(deckTab('resta'), findsOneWidget);
      expect(find.text('Nando & Beto'), findsOneWidget);
      // Três jogados e o que falta.
      expect(find.text('4 de 4'), findsOneWidget);
    });

    testWidgets('o jogo que resta é de outra categoria', (tester) async {
      await pumpPasse(
        tester,
        passeApp(
          [
            ...passePast(),
            lostKnockout,
            passeMatch(
              'outra-cat',
              categoryId: 'outra',
              rival: const ['Nando', 'Beto'],
              at: now.add(const Duration(minutes: 1)),
            ),
          ],
          focusedCategoryId: 'cat',
          tournament: passeTournament(otherOffers: const [_otherOffer]),
        ),
        size: _tall,
      );
      expect(find.text('Sua dupla foi eliminada'), findsOneWidget);
      expect(find.byKey(_story), findsOneWidget);
      expect(deckTab('outra-cat'), findsOneWidget);
    });

    testWidgets('o jogo que resta ainda não tem adversário', (tester) async {
      await pumpPasse(
        tester,
        passeApp([
          ...passePast(),
          lostKnockout,
          passeMatch(
            'terceiro',
            poolId: '',
            round: 2,
            rival: const [],
            at: now.add(const Duration(minutes: 1)),
          ),
        ]),
        size: _tall,
      );
      expect(find.text('Sua dupla foi eliminada'), findsOneWidget);
      expect(deckTab('terceiro'), findsOneWidget);
    });
  });

  group('o número da quadra manda no passe do chamado', () {
    for (final width in [320.0, 390.0]) {
      for (final scale in [1.0, 1.3, 2.0, 3.0]) {
        for (final court in ['3', '12']) {
          testWidgets('quadra $court, $width px, fonte $scale', (tester) async {
            await pumpPasse(
              tester,
              passeApp([
                passeMatch(
                  'n',
                  at: now,
                  startedAt: now,
                  court: 'Quadra $court',
                  queue: 'on_court',
                  status: 'In Progress',
                ),
              ], textScale: scale),
              size: Size(width, 844),
            );
            expect(tester.takeException(), isNull);
            final number = tester.getRect(find.text(court));
            expect(number.height, greaterThan(100));
            expect(number.width, greaterThan(70));
          });
        }
      }
    }
  });

  testWidgets('chamado: um nó só, ao vivo, com a chamada e a quadra', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpPasse(tester, passeApp([called]));
    const label = 'Você foi chamado. Quadra 3 liberada. Vai agora.';
    expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      isSemantics(label: label, isLiveRegion: true),
    );
    semantics.dispose();
  });

  testWidgets('toque duplo na chamada não dispara a pílula seguinte', (
    tester,
  ) async {
    await pumpPasse(tester, passeApp([called], disableAnimations: false));
    final spot = tester.getCenter(find.byKey(_pill));

    await tester.tapAt(spot);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 134));
    expect(find.text('Compartilhar placar'), findsOneWidget);
    await tester.tapAt(spot);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(BottomSheet), findsNothing);

    // Passada a trava, a pílula responde.
    await tester.tapAt(spot);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(BottomSheet), findsOneWidget);
    tester.takeException(); // O pôster não tem dados neste teste.
  });

  group('repescagem da dupla eliminação', () {
    final tournament = passeTournament(bracketFormat: 'double_elimination');
    final lostWinners = passeMatch(
      'wb',
      poolId: '',
      matchType: 'WB',
      round: 1,
      status: 'Completed',
      won: false,
      sets: const [(15, 21), (12, 21)],
      at: now.subtract(const Duration(minutes: 50)),
      endedAt: now.subtract(const Duration(minutes: 20)),
    );

    testWidgets('próxima', (tester) async {
      await pumpPasse(
        tester,
        passeApp([
          lostWinners,
          passeMatch(
            'n',
            poolId: '',
            matchType: 'LB',
            round: 1,
            at: now.add(const Duration(minutes: 1)),
          ),
        ], tournament: tournament),
        size: _tall,
      );
      expect(find.byType(FocusNextPass), findsOneWidget);
      expect(find.textContaining('Ainda dá título'), findsOneWidget);
      expect(find.textContaining('REPESCAGEM'), findsWidgets);
      expect(find.text('ONDE VOCÊ ESTÁ · DUPLA ELIMINATÓRIA'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ao vivo mantém a frase de contexto', (tester) async {
      await pumpPasse(
        tester,
        passeApp([
          lostWinners,
          liveOf(poolId: '', matchType: 'LB'),
        ], tournament: tournament),
        size: _tall,
      );
      expect(
        find.descendant(
          of: find.byType(FocusLivePass),
          matching: find.textContaining('Ainda dá título'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('ao vivo mantém o check-in liberado', (tester) async {
    await pumpPasse(tester, passeApp([liveOf(checkIn: 'present')]));
    expect(find.text('CHECK-IN LIBERADO'), findsOneWidget);
    await pumpPasse(tester, const SizedBox());
    await pumpPasse(tester, passeApp([liveOf()]));
    expect(find.text('CHECK-IN LIBERADO'), findsNothing);
  });

  testWidgets('a fase da próxima sai da categoria dela', (tester) async {
    TournamentMatchCardViewModel first(String id, String category) =>
        passeMatch(
          id,
          categoryId: category,
          poolId: '',
          matchType: 'knockout',
          round: 1,
          involvesMe: false,
        );
    await pumpPasse(
      tester,
      passeApp(
        [
          for (var i = 0; i < 4; i++) first('q$i', 'cat'),
          first('semi', 'outra'),
          passeMatch(
            'n',
            categoryId: 'outra',
            poolId: '',
            matchType: 'knockout',
            round: 1,
            at: now.add(const Duration(minutes: 1)),
          ),
        ],
        focusedCategoryId: 'cat',
        tournament: passeTournament(otherOffers: const [_otherOffer]),
      ),
    );
    expect(find.byType(FocusNextPass), findsOneWidget);
    expect(find.textContaining('QUARTAS'), findsNothing);
    expect(find.textContaining('SEMIFINAIS'), findsWidgets);
  });

  test('a rodada King of the Court do atleta entra na barra do dia', () {
    final koc = TournamentMatch(
      id: 'koc',
      tournamentId: 't1',
      categoryId: 'cat',
      round: 1,
      matchType: 'koc_round',
      poolId: '',
      teamAId: '',
      teamBId: '',
      status: 'In Progress',
      resultA: '',
      resultB: '',
      isGroupMatch: false,
      matchNumber: 1,
      scheduleTime: now.toUtc(),
      kocTeamIds: const ['k1', myTeam],
    );
    final day = focusDayMatchesOf(
      [koc, for (final c in passePast()) c.match],
      const {myTeam},
      now,
      tournamentRunningToday: true,
    );
    final progress = focusDayProgressOf(day, const {myTeam}, now);
    expect((progress.position, progress.total), (3, 3));
    expect(progress.segments.last.kind, FocusDaySegmentKind.live);
    expect(focusDayMatchesOf([koc], const {'outro'}, now), isEmpty);
  });

  group('telas largas', () {
    for (final size in const [Size(1024, 768), Size(844, 390)]) {
      testWidgets('$size: conteúdo e dock centrados', (tester) async {
        for (final card in [
          called,
          liveOf(),
          passeMatch('n', at: now.add(const Duration(minutes: 1))),
        ]) {
          await pumpPasse(tester, const SizedBox());
          await pumpPasse(tester, passeApp([card]), size: size);
          expect(tester.takeException(), isNull);
          for (final finder in [
            find.byType(FocusPass),
            find.byKey(_pill),
            find.byKey(const Key('focus-dock-surface')),
            find.byKey(const Key('focus-header-content')),
          ]) {
            final rect = tester.getRect(finder);
            expect(
              rect.width,
              lessThanOrEqualTo(NexaBreakpoints.readableContentWidth),
            );
            expect(rect.center.dx, closeTo(size.width / 2, 1));
          }
        }
      });
    }
  });

  testWidgets('ponto marcado redesenha o cabeçalho e a seção, não a casca', (
    tester,
  ) async {
    final stream = StreamController<List<TournamentMatchCardViewModel>>();
    addTearDown(stream.close);
    stream.add([liveOf()]);
    await pumpPasse(tester, passeApp(const [], cardsStream: stream.stream));
    final dock = tester.widget(find.byType(FocusDock));
    final header = tester.widget(find.byType(FocusHeader));

    stream.add([
      passeMatch(
        'n',
        at: now,
        startedAt: now,
        status: 'In Progress',
        sets: const [(21, 18), (15, 11)],
        currentSet: 1,
      ),
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('15'), findsOneWidget);
    expect(tester.widget(find.byType(FocusDock)), same(dock));
    expect(tester.widget(find.byType(FocusHeader)), same(header));

    // O que a casca usa mudou (a chave nasceu): aí ela acompanha.
    stream.add([liveOf(), passeMatch('k', poolId: '', matchType: 'knockout')]);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('focus-dock-chave')), findsOneWidget);
  });

  group('rolar para longe e voltar', () {
    final list = find.byType(Scrollable).first;
    Future<void> roundTrip(WidgetTester tester) async {
      tester.state<ScrollableState>(list).position.jumpTo(1400);
      await tester.pump();
      await tester.pump();
      tester.state<ScrollableState>(list).position.jumpTo(0);
      await tester.pump();
    }

    testWidgets('o ao vivo não vira de novo', (tester) async {
      await pumpPasse(
        tester,
        passeApp([
          for (var i = 0; i < 24; i++) _played(i),
          liveOf(),
        ], disableAnimations: false),
      );
      await tester.pump(const Duration(seconds: 1));
      final flat = tester.getRect(find.text('AO VIVO'));
      await roundTrip(tester);
      expect(tester.getRect(find.text('AO VIVO')), flat);
    });

    testWidgets('o baralho aberto continua aberto', (tester) async {
      await pumpPasse(
        tester,
        passeApp(
          [
            for (var i = 0; i < 4; i++) _played(i),
            passeMatch('n', at: now.add(const Duration(minutes: 1))),
          ],
          // Celular deitado e fonte grande: o que vem depois do baralho passa
          // de uma tela, e ele sai da lista.
          textScale: 2,
          tournament: passeTournament(bracketFormat: 'double_elimination'),
        ),
        size: const Size(568, 320),
      );
      await tester.ensureVisible(find.byKey(const Key('focus-deck-more')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('focus-deck-more')));
      await tester.pump();
      await roundTrip(tester);
      expect(find.byKey(const Key('focus-deck-more')), findsNothing);
    });
  });
}

TournamentMatchCardViewModel _played(int i) {
  final at = DateTime.now().subtract(Duration(minutes: 5 * (30 - i)));
  return passeMatch(
    'd$i',
    rival: ['Rival $i', 'Par $i'],
    number: i + 1,
    status: 'Completed',
    at: at,
    endedAt: at,
    sets: const [(21, 10), (21, 12)],
    won: true,
  );
}
