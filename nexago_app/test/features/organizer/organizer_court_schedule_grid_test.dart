import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/match_ops_models.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/schedule_grid_logic.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_court_schedule_grid_widgets.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

const _day = '2026-06-16';

TournamentMatch _match({
  String id = 'm1',
  String status = TournamentMatchStatus.scheduled,
  required DateTime scheduleTime,
  DateTime? scheduleEndTime,
  String courtId = 'Q1',
  String categoryId = 'cat1',
  String teamBId = 'b',
  String teamBDescription = 'Bruno Lima / Carlos Melo',
  int matchNumber = 7,
  List<TournamentMatchSet> sets = const [],
}) {
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: categoryId,
    round: 1,
    matchType: 'wb',
    poolId: '',
    isGroupMatch: false,
    teamAId: 'a',
    teamBId: teamBId,
    status: status,
    resultA: '',
    resultB: '',
    matchNumber: matchNumber,
    courtId: courtId,
    scheduleTime: scheduleTime,
    scheduleEndTime: scheduleEndTime,
    teamADescription: 'Igor Souza / João Reis',
    teamBDescription: teamBDescription,
    sets: sets,
  );
}

DateTime _at(int hour, [int minute = 0]) => nexagoEventDateTime(
      year: 2026,
      month: 6,
      day: 16,
      hour: hour,
      minute: minute,
    );

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1180, 820),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
}

Widget _body(List<TournamentMatch> matches, {Map<String, String>? names}) {
  final slots = ScheduleGridLogic.gridTimeSlotsForDay(dayKey: _day);
  return ScheduleGridBody(
    courts: const [
      TournamentCourt(id: 'Q1', name: 'Quadra Central', order: 0),
      TournamentCourt(id: 'Q2', name: 'Quadra 2', order: 1),
    ],
    slots: slots,
    gridStart: slots.first,
    matchesByCourt: ScheduleGridLogic.matchesByCourtId(matches),
    categoryLabelsByMatchId: names ?? const {},
    categoryAccentByCategoryId: ScheduleGridLogic.categoryTones(['cat1']),
    categoryMatchesByCategoryId: const {},
    enrichedByMatchId: const {},
    defaultDurationMin: 30,
    selectedDayKey: _day,
    courtColumnWidth: 200,
    onMatchTap: (_) {},
    onDropMatch: (_, __, ___) async {},
  );
}

Color _statusBarColor(WidgetTester tester, String matchId) {
  final bar = tester.widget<ColoredBox>(
    find.descendant(
      of: find.byKey(ValueKey('schedule-grid-card-$matchId')),
      matching: find.byKey(const ValueKey('schedule-grid-card-status-bar')),
    ),
  );
  return bar.color;
}

void main() {
  setUpAll(() async {
    await initializeNexagoEventTimezone();
  });

  group('ScheduleGridHeader', () {
    testWidgets('mostra título, torneio em caixa alta e as ações', (
      tester,
    ) async {
      var autoTaps = 0;
      await _pump(
        tester,
        ScheduleGridHeader(
          title: 'Agendamento de jogos',
          subtitle: 'Copa Verão',
          onBack: () {},
          actions: [
            ScheduleGridMiniButton(
              icon: Icons.schedule_rounded,
              label: 'Auto-agendar dia',
              onPressed: () => autoTaps++,
            ),
            const ScheduleGridMiniButton(
              icon: Icons.format_list_bulleted_rounded,
              label: 'Fila de partidas',
              onPressed: null,
            ),
          ],
        ),
      );

      expect(find.text('Agendamento de jogos'), findsOneWidget);
      expect(find.text('COPA VERÃO'), findsOneWidget);
      await tester.tap(find.text('Auto-agendar dia'));
      expect(autoTaps, 1);
      expect(
        tester.getSize(find.byType(ScheduleGridMiniButton).first).height,
        ScheduleGridMiniButton.height,
      );
      // Sem partida na fila, o botão fica apagado.
      final disabled = tester.widget<Opacity>(
        find.ancestor(
          of: find.text('Fila de partidas'),
          matching: find.byType(Opacity),
        ),
      );
      expect(disabled.opacity, lessThan(1));
    });

    testWidgets('no celular as ações descem para baixo do título', (
      tester,
    ) async {
      await _pump(
        tester,
        ScheduleGridHeader(
          title: 'Agendamento de jogos',
          onBack: () {},
          actions: [
            ScheduleGridMiniButton(
              icon: Icons.schedule_rounded,
              label: 'Auto-agendar dia',
              onPressed: () {},
            ),
          ],
        ),
        size: const Size(390, 844),
      );

      final title = tester.getRect(find.text('Agendamento de jogos'));
      final action = tester.getRect(find.text('Auto-agendar dia'));
      expect(action.top, greaterThan(title.bottom));
    });
  });

  group('ScheduleGridDayChips', () {
    testWidgets('mostra o dia como dd/MM com o total agendado', (
      tester,
    ) async {
      String? picked;
      await _pump(
        tester,
        ScheduleGridDayChips(
          dayKeys: const ['2026-06-16', '2026-06-17'],
          selectedDayKey: '2026-06-16',
          scheduledCountByDay: const {'2026-06-16': 4},
          onDaySelected: (key) => picked = key,
        ),
      );

      expect(find.text('16/06'), findsOneWidget);
      expect(find.text('17/06'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      // Dia sem partida agendada não mostra contador zerado.
      expect(find.text('0'), findsNothing);
      await tester.tap(find.text('17/06'));
      expect(picked, '2026-06-17');
    });

    testWidgets('com um dia só o rótulo fica parado', (tester) async {
      await _pump(
        tester,
        ScheduleGridDayChips(
          dayKeys: const ['2026-06-16'],
          selectedDayKey: '2026-06-16',
          onDaySelected: (_) {},
        ),
      );
      expect(find.text('16/06'), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
    });
  });

  group('ScheduleGridCourtHeaders', () {
    testWidgets('mostra só o nome da quadra, como o portal', (tester) async {
      await _pump(
        tester,
        const ScheduleGridCourtHeaders(
          courts: [TournamentCourt(id: 'Q1', name: 'Quadra Central', order: 0)],
          timeColumnWidth: ScheduleGridLogic.timeColumnWidth,
          courtColumnWidth: 200,
        ),
      );
      expect(find.text('Quadra Central'), findsOneWidget);
      expect(find.text('Q1'), findsNothing);
    });
  });

  group('ScheduleGridBody', () {
    testWidgets('card com horário real, equipes e meta', (tester) async {
      final match = _match(
        scheduleTime: _at(8, 10),
        scheduleEndTime: _at(9),
      );
      await _pump(
        tester,
        SizedBox(height: 700, child: _body([match])),
      );

      expect(find.text('08:10–09:00'), findsOneWidget);
      expect(find.text('Igor Souza / João Reis'), findsOneWidget);
      expect(find.text('Bruno Lima / Carlos Melo'), findsOneWidget);
      expect(find.textContaining('#7'), findsOneWidget);
      expect(find.text('AO VIVO'), findsNothing);
      expect(find.text('Quadra Central'), findsNothing);
    });

    testWidgets('card fica na hora real e cresce com a duração', (
      tester,
    ) async {
      final match = _match(
        scheduleTime: _at(8, 10),
        scheduleEndTime: _at(9),
      );
      final slots = ScheduleGridLogic.gridTimeSlotsForDay(dayKey: _day);
      await _pump(
        tester,
        SizedBox(height: 700, child: _body([match])),
      );

      final card = find.byKey(const ValueKey('schedule-grid-card-m1'));
      // O rótulo da primeira hora sobe 6 px da linha do topo da grade.
      final gridTop = tester.getTopLeft(find.text('07:00')).dy + 6;
      final scale = ScheduleGridLogic.gridScale(
        slots: slots,
        gridStart: slots.first,
        matches: [match],
        defaultDurationMin: 30,
      );
      final span = ScheduleGridLogic.matchSpan(
        match: match,
        gridStart: slots.first,
        defaultDurationMin: 30,
      );
      // 08:10 numa grade que começa às 07:00 → 70 min na escala base.
      expect(
        tester.getTopLeft(card).dy - gridTop,
        closeTo(scale.minuteToY(70) + 1, 0.01),
      );
      expect(
          tester.getSize(card).height, closeTo(scale.blockHeight(span), 0.01));
      expect(
        tester.getSize(card).height,
        closeTo(50 * ScheduleGridScale.basePxPerMin - 3, 0.01),
      );
    });

    testWidgets('a cor do card segue o status, como no portal', (
      tester,
    ) async {
      final matches = [
        _match(id: 'pending', scheduleTime: _at(7)),
        _match(
          id: 'live',
          courtId: 'Q2',
          status: TournamentMatchStatus.inProgress,
          scheduleTime: _at(7),
        ),
        _match(
          id: 'done',
          status: TournamentMatchStatus.completed,
          scheduleTime: _at(8),
          sets: const [TournamentMatchSet(a: 21, b: 15)],
        ),
      ];
      await _pump(
        tester,
        SizedBox(height: 700, child: _body(matches)),
      );
      final colors = tester.element(find.byType(ScheduleGridBody)).themeColors;

      expect(_statusBarColor(tester, 'pending'), colors.pending);
      expect(_statusBarColor(tester, 'live'), colors.live);
      expect(_statusBarColor(tester, 'done'), colors.win);
      expect(find.text('AO VIVO'), findsOneWidget);
      expect(find.textContaining('21-15'), findsOneWidget);
    });

    testWidgets('lado sem equipe aparece apagado, sem rosto', (tester) async {
      final match = _match(
        scheduleTime: _at(7),
        teamBId: '',
        teamBDescription: 'Vencedor do jogo 12',
      );
      await _pump(
        tester,
        SizedBox(height: 700, child: _body([match])),
      );
      expect(find.textContaining('Vencedor'), findsOneWidget);
      // Dois lados: um com rostos, outro com o círculo vazio.
      expect(find.byType(ScheduleGridTeamFaces), findsOneWidget);
    });

    testWidgets('nome da categoria só aparece quando informado', (
      tester,
    ) async {
      final match = _match(scheduleTime: _at(7));
      await _pump(
        tester,
        SizedBox(
          height: 700,
          child: _body([match], names: const {'m1': 'Masculino Open'}),
        ),
      );
      expect(find.textContaining('Masculino Open'), findsOneWidget);
    });
  });
}
