import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_live_board.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_views_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_group_standings_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/sections/focus_grupo_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_live_pass.dart';

Widget _wrap(Widget child, {bool screenReader = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      accessibleNavigation: screenReader,
      disableAnimations: true,
    ),
    child: Scaffold(body: child),
  ),
);

TournamentPoolStandingsGroup _group(String id) => TournamentPoolStandingsGroup(
  poolId: id,
  poolLabel: 'Grupo $id',
  rows: const [],
  teamCount: 4,
  matchCount: 6,
  isComplete: false,
);

const _view = NextMatchView(
  matchId: 'm1',
  kicker: '',
  numberLabel: null,
  timeLabel: '',
  countdown: null,
  courtLabel: null,
  bestOfLabel: '',
  formatLabel: '',
  countdownClock: null,
  scheduleTime: null,
  checkedIn: false,
  live: true,
  liveScoreLine: null,
  sideA: DuoView(
    teamId: 'a',
    name: 'Ana / Bia',
    isMe: true,
    standingLine: null,
  ),
  sideB: DuoView(
    teamId: 'b',
    name: 'Lia / Eva',
    isMe: false,
    standingLine: null,
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('spokenScoreLine', () {
    test('troca traços e o ponto do meio por fala', () {
      expect(spokenScoreLine('21-15 · 2º set 12-9'), '21 a 15, 2º set 12 a 9');
      expect(
        spokenScoreLine('1–0 · 2º set 5-4 · 40-15'),
        '1 a 0, 2º set 5 a 4, 40 a 15',
      );
      expect(
        spokenScoreLine('1–1 · super tie-break 7-5'),
        '1 a 1, super tie-break 7 a 5',
      );
    });
  });

  testWidgets('abas de grupo: botão, selecionada, "o seu" e alvo de 44', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    int? chosen;
    await tester.pumpWidget(
      _wrap(
        FocusStandingsGroupChips(
          groups: [_group('A'), _group('B')],
          selectedIndex: 0,
          athletePoolId: 'A',
          onSelected: (i) => chosen = i,
        ),
      ),
    );

    final tabA = find.byKey(const ValueKey('focus-group-tab-A'));
    expect(
      tester.getSemantics(tabA),
      containsSemantics(
        label: 'Grupo A, o seu',
        isButton: true,
        isSelected: true,
      ),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('focus-group-tab-B'))),
      containsSemantics(label: 'Grupo B', isButton: true, isSelected: false),
    );
    expect(tester.getSize(tabA).height, greaterThanOrEqualTo(44));

    await tester.tap(find.byKey(const ValueKey('focus-group-tab-B')));
    expect(chosen, 1);
    semantics.dispose();
  });

  group('placar da partida do atleta', () {
    late List<Map<Object?, Object?>> announced;

    setUp(() {
      announced = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(SystemChannels.accessibility, (
            message,
          ) async {
            final map = message as Map<Object?, Object?>;
            if (map['type'] == 'announce') announced.add(map);
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          );
    });

    /// 1–0 em sets, [mine]–4 em games no segundo.
    Widget live(int mine, {bool screenReader = true}) => _wrap(
      ListView(
        children: [
          FocusLivePass(
            view: _view,
            card: null,
            kicker: 'MISTO B',
            minHeight: 500,
            onOpenMatch: () {},
            board: FocusLiveBoard(
              setNumber: 2,
              superTiebreak: false,
              mySets: 1,
              theirSets: 0,
              myPoints: '$mine',
              theirPoints: '4',
              myGames: null,
              theirGames: null,
              iServe: true,
              sets: const [],
            ),
          ),
        ],
      ),
      screenReader: screenReader,
    );

    testWidgets('lê o placar por extenso, não soletrado', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(live(5));

      expect(
        find.bySemanticsLabel(RegExp('Placar: 1 a 0, 2º set 5 a 4')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('com leitor de tela ligado, anuncia quando o placar muda', (
      tester,
    ) async {
      await tester.pumpWidget(live(5));
      await tester.pumpWidget(live(6));

      expect(announced, hasLength(1));
      final data = announced.single['data'] as Map<Object?, Object?>;
      expect(data['message'], 'Placar: 1 a 0, 2º set 6 a 4');
    });

    testWidgets('sem leitor de tela, não anuncia nada', (tester) async {
      await tester.pumpWidget(live(5, screenReader: false));
      await tester.pumpWidget(live(6, screenReader: false));

      expect(announced, isEmpty);
    });
  });
}
