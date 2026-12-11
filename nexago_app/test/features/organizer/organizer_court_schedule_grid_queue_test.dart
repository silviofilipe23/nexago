import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/match_ops_models.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/schedule_grid_logic.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/schedule_grid_queue_logic.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/schedule_grid_related_logic.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_court_schedule_grid_card.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_court_schedule_grid_queue.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_court_schedule_grid_widgets.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

const _day = '2026-06-16';
const _courts = [
  TournamentCourt(id: 'Q1', name: 'Quadra 1', order: 0),
  TournamentCourt(id: 'Q2', name: 'Quadra 2', order: 1),
];

TournamentMatch _match({
  required String id,
  int matchNumber = 1,
  String status = TournamentMatchStatus.scheduled,
  String matchType = 'wb',
  String teamAId = 'a',
  String teamBId = 'b',
  String courtId = '',
  DateTime? scheduleTime,
  String dayKey = '',
}) {
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: 'cat1',
    round: 1,
    matchType: matchType,
    poolId: '',
    isGroupMatch: false,
    teamAId: teamAId,
    teamBId: teamBId,
    status: status,
    resultA: '',
    resultB: '',
    matchNumber: matchNumber,
    courtId: courtId,
    scheduleTime: scheduleTime,
    dayKey: dayKey,
    teamADescription: 'Igor Souza / João Reis',
    teamBDescription:
        teamBId.isEmpty ? 'Vencedor do jogo 3' : 'Bruno Lima / Carlos Melo',
  );
}

DateTime _at(int day, int hour, [int minute = 0]) => nexagoEventDateTime(
      year: 2026,
      month: 6,
      day: day,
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

Widget _panel({
  required List<TournamentMatch> matches,
  TournamentMatch? selected,
  bool onlyReady = false,
  ValueChanged<TournamentMatch>? onSelect,
  VoidCallback? onDismiss,
  ValueChanged<bool>? onOnlyReadyChanged,
  ValueChanged<String?>? onCourtChange,
  bool busy = false,
  VoidCallback? onUnschedule,
  List<ScheduleGridRelatedMatch> related = const [],
  ValueChanged<String>? onFocusTeam,
  bool filtered = false,
}) {
  return SizedBox(
    width: ScheduleGridQueueLogic.panelWidth,
    height: 760,
    child: ScheduleGridQueuePanel(
      matches: matches,
      courts: _courts,
      selectedMatch: selected,
      onlyReady: onlyReady,
      defaultDurationMin: 40,
      onSelect: onSelect ?? (_) {},
      onDismissSelection: onDismiss ?? () {},
      onOnlyReadyChanged: onOnlyReadyChanged ?? (_) {},
      onCourtChange: onCourtChange,
      busy: busy,
      onUnschedule: onUnschedule,
      related: related,
      onFocusTeam: onFocusTeam,
      filtered: filtered,
    ),
  );
}

Widget _body({
  TournamentMatch? armed,
  bool externalDragging = false,
  ValueListenable<Offset?>? externalDragPosition,
  Map<String, List<TournamentMatch>> matchesByCourt = const {},
  Set<String> dimmedMatchIds = const {},
  Set<String> relatedMatchIds = const {},
  ValueChanged<TournamentMatch>? onMatchTap,
  required Future<void> Function(TournamentMatch, String, DateTime) onDrop,
}) {
  final slots = ScheduleGridLogic.gridTimeSlotsForDay(dayKey: _day);
  return ScheduleGridBody(
    courts: _courts,
    slots: slots,
    gridStart: slots.first,
    matchesByCourt: matchesByCourt,
    categoryLabelsByMatchId: const {},
    categoryAccentByCategoryId: const {},
    categoryMatchesByCategoryId: const {},
    enrichedByMatchId: const {},
    defaultDurationMin: 30,
    selectedDayKey: _day,
    courtColumnWidth: 200,
    armedMatch: armed,
    externalDragging: externalDragging,
    externalDragPosition: externalDragPosition,
    dimmedMatchIds: dimmedMatchIds,
    relatedMatchIds: relatedMatchIds,
    onMatchTap: onMatchTap ?? (_) {},
    onDropMatch: onDrop,
  );
}

/// Deslocamento da rolagem vertical da grade.
double _gridScrollOffset(WidgetTester tester) {
  final scrollable = tester.state<ScrollableState>(
    find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ),
  );
  return scrollable.position.pixels;
}

/// Ponto global perto da borda de baixo da grade (dentro da faixa de 88).
Offset _nearBottomEdge(WidgetTester tester) {
  final rect = tester.getRect(
    find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ),
  );
  return Offset(rect.left + 150, rect.bottom - 10);
}

void main() {
  setUpAll(() async {
    await initializeNexagoEventTimezone();
  });

  group('ScheduleGridQueueLogic.queue', () {
    test('tira as partidas da grade do dia, encerradas e canceladas', () {
      final matches = [
        _match(id: 'grid', matchNumber: 1),
        _match(id: 'done', status: TournamentMatchStatus.completed),
        _match(id: 'canceled', status: TournamentMatchStatus.canceled),
        _match(id: 'waiting', matchNumber: 4),
      ];
      final queue = ScheduleGridQueueLogic.queue(
        allMatches: matches,
        onGridIds: {'grid'},
      );
      expect(queue.map((m) => m.id), ['waiting']);
    });

    test('ordena pelo número do jogo', () {
      final queue = ScheduleGridQueueLogic.queue(
        allMatches: [
          _match(id: 'c', matchNumber: 9),
          _match(id: 'a', matchNumber: 2),
          _match(id: 'b', matchNumber: 5),
        ],
        onGridIds: const {},
      );
      expect(queue.map((m) => m.id), ['a', 'b', 'c']);
    });

    test('partida agendada em outro dia continua na fila', () {
      final queue = ScheduleGridQueueLogic.queue(
        allMatches: [
          _match(
            id: 'other-day',
            courtId: 'Q1',
            scheduleTime: _at(17, 9),
            dayKey: '2026-06-17',
          ),
        ],
        onGridIds: const {},
      );
      expect(queue, hasLength(1));
    });

    test('"só com as equipes definidas" esconde lado em aberto', () {
      final matches = [
        _match(id: 'ready'),
        _match(id: 'open', teamBId: ''),
        _match(id: 'koc', matchType: 'koc round', teamAId: '', teamBId: ''),
      ];
      final queue = ScheduleGridQueueLogic.queue(
        allMatches: matches,
        onGridIds: const {},
        onlyReady: true,
      );
      expect(queue.map((m) => m.id), ['ready', 'koc']);
    });
  });

  group('ScheduleGridQueueLogic', () {
    test('a fila vai ao lado quando cabem duas quadras e os 300 da fila', () {
      // iPad deitado: 1180 menos a barra de 88 e as margens de 32.
      expect(ScheduleGridQueueLogic.fitsBeside(1180 - 88 - 64), isTrue);
      // iPad em pé: a fila desce para baixo da grade.
      expect(ScheduleGridQueueLogic.fitsBeside(820 - 88 - 64), isFalse);
    });

    test('título e vazio seguem o portal', () {
      expect(ScheduleGridQueueLogic.title(0), 'Fila de partidas');
      expect(ScheduleGridQueueLogic.title(3), 'Fila de partidas (3)');
      expect(
        ScheduleGridQueueLogic.emptyLabel(onlyReady: false),
        'Nenhuma partida aguardando horário',
      );
      expect(
        ScheduleGridQueueLogic.emptyLabel(onlyReady: true),
        'Nenhuma partida neste filtro',
      );
    });

    test('rótulos de horário usam o dia da jornada', () {
      final match = _match(
        id: 'm',
        courtId: 'Q2',
        scheduleTime: _at(17, 0, 30),
        dayKey: '2026-06-16',
      );
      expect(
        ScheduleGridQueueLogic.scheduledElsewhereLabel(match),
        'agendada 16/06 às 00:30',
      );
      expect(
        ScheduleGridQueueLogic.scheduleLabel(match, _courts),
        '16/06 · 00:30 · Quadra 2',
      );
    });

    test('a dica traz a duração padrão', () {
      expect(
        ScheduleGridQueueLogic.hint(selected: null, defaultDurationMin: 40),
        endsWith('Duração padrão: 40 min.'),
      );
    });
  });

  group('ScheduleGridQueuePanel', () {
    testWidgets('mostra o título com o total, as partidas e a dica', (
      tester,
    ) async {
      TournamentMatch? tapped;
      final matches = [
        _match(id: 'm1', matchNumber: 3),
        _match(id: 'm2', matchNumber: 8, teamBId: ''),
      ];
      await _pump(
        tester,
        _panel(matches: matches, onSelect: (m) => tapped = m),
      );

      expect(find.text('AGUARDANDO HORÁRIO'), findsOneWidget);
      expect(find.text('Fila de partidas (2)'), findsOneWidget);
      expect(find.textContaining('#3'), findsOneWidget);
      expect(find.textContaining('Vencedor do jogo 3'), findsOneWidget);
      expect(find.textContaining('Duração padrão: 40 min.'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('schedule-grid-queue-item-m1')),
      );
      expect(tapped?.id, 'm1');
    });

    testWidgets('fila vazia mostra o aviso do portal', (tester) async {
      await _pump(tester, _panel(matches: const []));
      expect(find.text('Fila de partidas'), findsOneWidget);
      expect(find.text('Nenhuma partida aguardando horário'), findsOneWidget);
    });

    testWidgets('partida selecionada aparece no topo e pode ser cancelada', (
      tester,
    ) async {
      var dismissed = false;
      final match = _match(id: 'm1', matchNumber: 3);
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          onDismiss: () => dismissed = true,
        ),
      );

      expect(find.text('PARTIDA SELECIONADA'), findsOneWidget);
      expect(find.text('Sem horário'), findsOneWidget);
      expect(
        find.text('Toque num horário livre da grade pra agendar.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Cancelar seleção'));
      expect(dismissed, isTrue);
    });

    testWidgets('o filtro "só com as equipes definidas" avisa a mudança', (
      tester,
    ) async {
      bool? value;
      await _pump(
        tester,
        _panel(matches: const [], onOnlyReadyChanged: (v) => value = v),
      );
      await tester.tap(find.text('Só com as equipes definidas'));
      expect(value, isTrue);
    });
  });

  group('ScheduleGridQueueLogic — só a quadra', () {
    test('partida sem horário pode receber só a quadra', () {
      expect(
          ScheduleGridQueueLogic.canAssignCourtOnly(_match(id: 'm')), isTrue);
      expect(
        ScheduleGridQueueLogic.canAssignCourtOnly(
            _match(id: 'm', courtId: 'Q1')),
        isTrue,
      );
    });

    test('com horário, encerrada ou cancelada não recebe só a quadra', () {
      expect(
        ScheduleGridQueueLogic.canAssignCourtOnly(
          _match(id: 'm', courtId: 'Q1', scheduleTime: _at(16, 9)),
        ),
        isFalse,
      );
      expect(
        ScheduleGridQueueLogic.canAssignCourtOnly(
          _match(id: 'm', status: TournamentMatchStatus.completed),
        ),
        isFalse,
      );
      expect(
        ScheduleGridQueueLogic.canAssignCourtOnly(
          _match(id: 'm', status: TournamentMatchStatus.canceled),
        ),
        isFalse,
      );
    });

    test('ao vivo: só quando ainda não tem quadra', () {
      expect(
        ScheduleGridQueueLogic.canAssignCourtOnly(
          _match(id: 'm', status: TournamentMatchStatus.inProgress),
        ),
        isTrue,
      );
      expect(
        ScheduleGridQueueLogic.canAssignCourtOnly(
          _match(
            id: 'm',
            status: TournamentMatchStatus.inProgress,
            courtId: 'Q1',
          ),
        ),
        isFalse,
      );
    });

    test('textos de dica e de aviso seguem o portal', () {
      expect(
        ScheduleGridQueueLogic.courtOnlyHint(hasCourt: false),
        'Dá pra definir a quadra agora e o horário depois.',
      );
      expect(
        ScheduleGridQueueLogic.courtOnlyHint(hasCourt: true),
        'As atletas já veem a quadra. O horário pode vir depois.',
      );
      expect(
        ScheduleGridQueueLogic.courtOnlyFeedback('Quadra 2'),
        'Quadra 2 definida — as atletas já veem a quadra. Falta o horário.',
      );
      expect(
        ScheduleGridQueueLogic.courtOnlyFeedback(null),
        'Quadra removida da partida.',
      );
    });
  });

  group('Partida selecionada — só a quadra', () {
    const courtPicker = ValueKey('schedule-grid-queue-court-picker');
    const q1 = ValueKey('schedule-grid-queue-court-Q1');
    const q2 = ValueKey('schedule-grid-queue-court-Q2');

    testWidgets('sem horário mostra as quadras e grava a escolhida', (
      tester,
    ) async {
      final changes = <String?>[];
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onCourtChange: changes.add),
      );

      expect(find.byKey(courtPicker), findsOneWidget);
      expect(find.text('QUADRA'), findsOneWidget);
      expect(
        find.text('Dá pra definir a quadra agora e o horário depois.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(q2));
      expect(changes, ['Q2']);
    });

    testWidgets('tocar na quadra já escolhida tira a quadra', (tester) async {
      final changes = <String?>[];
      final match = _match(id: 'm1', courtId: 'Q1');
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onCourtChange: changes.add),
      );

      expect(
        find.text('As atletas já veem a quadra. O horário pode vir depois.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(q1));
      expect(changes, [null]);

      await tester.tap(find.byKey(q2));
      expect(changes, [null, 'Q2']);
    });

    testWidgets('a quadra escolhida fica em destaque', (tester) async {
      final match = _match(id: 'm1', courtId: 'Q2');
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onCourtChange: (_) {}),
      );

      final active = tester.widget<Material>(find.byKey(q2));
      final idle = tester.widget<Material>(find.byKey(q1));
      expect(active.color, AppColors.brand);
      expect(idle.color, isNot(AppColors.brand));
    });

    testWidgets('gravando, os chips ficam travados', (tester) async {
      final changes = <String?>[];
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          onCourtChange: changes.add,
          busy: true,
        ),
      );

      await tester.tap(find.byKey(q1));
      expect(changes, isEmpty);
    });

    testWidgets('partida com horário não mostra as quadras', (tester) async {
      final match = _match(
        id: 'm1',
        courtId: 'Q1',
        scheduleTime: _at(17, 9),
        dayKey: '2026-06-17',
      );
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onCourtChange: (_) {}),
      );

      expect(find.byKey(courtPicker), findsNothing);
      expect(
        find.text('Toque num horário livre da grade pra reagendar.'),
        findsOneWidget,
      );
    });

    testWidgets('ao vivo com quadra não troca a quadra por aqui', (
      tester,
    ) async {
      final match = _match(
        id: 'm1',
        status: TournamentMatchStatus.inProgress,
        courtId: 'Q1',
      );
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onCourtChange: (_) {}),
      );
      expect(find.byKey(courtPicker), findsNothing);
    });

    testWidgets('sem quem grave a quadra, as quadras não aparecem', (
      tester,
    ) async {
      final match = _match(id: 'm1');
      await _pump(tester, _panel(matches: [match], selected: match));
      expect(find.byKey(courtPicker), findsNothing);
    });

    testWidgets('a escolha da quadra não agenda nem tira a seleção', (
      tester,
    ) async {
      var dismissed = false;
      TournamentMatch? reselected;
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          onCourtChange: (_) {},
          onDismiss: () => dismissed = true,
          onSelect: (m) => reselected = m,
        ),
      );

      await tester.tap(find.byKey(q1));
      expect(dismissed, isFalse);
      expect(reselected, isNull);
      expect(find.text('PARTIDA SELECIONADA'), findsOneWidget);
    });
  });

  group('ScheduleGridQueueLogic — remover horário', () {
    test('partida marcada que não começou pode perder o horário', () {
      expect(
        ScheduleGridQueueLogic.canUnschedule(
          _match(id: 'm', courtId: 'Q1', scheduleTime: _at(17, 9)),
        ),
        isTrue,
      );
    });

    test('sem horário, encerrada, cancelada ou em andamento não', () {
      expect(
        ScheduleGridQueueLogic.canUnschedule(_match(id: 'm', courtId: 'Q1')),
        isFalse,
      );
      for (final status in [
        TournamentMatchStatus.completed,
        TournamentMatchStatus.canceled,
        TournamentMatchStatus.inProgress,
      ]) {
        expect(
          ScheduleGridQueueLogic.canUnschedule(
            _match(
              id: 'm',
              status: status,
              courtId: 'Q1',
              scheduleTime: _at(17, 9),
            ),
          ),
          isFalse,
          reason: status,
        );
      }
    });

    test('aviso igual ao do portal', () {
      expect(
        ScheduleGridQueueLogic.unscheduleFeedback,
        'Horário removido — partida de volta à fila.',
      );
    });
  });

  group('Partida selecionada — remover horário', () {
    const button = ValueKey('schedule-grid-queue-unschedule');

    TournamentMatch scheduledElsewhere({String status = 'Scheduled'}) => _match(
          id: 'm1',
          status: status,
          courtId: 'Q1',
          scheduleTime: _at(17, 9),
          dayKey: '2026-06-17',
        );

    testWidgets('partida com horário mostra "Remover horário" e avisa', (
      tester,
    ) async {
      var removed = 0;
      final match = scheduledElsewhere();
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          onUnschedule: () => removed++,
        ),
      );

      expect(find.text('Remover horário'), findsOneWidget);
      expect(find.text('17/06 · 09:00 · Quadra 1'), findsOneWidget);
      await tester.tap(find.byKey(button));
      expect(removed, 1);
    });

    testWidgets('partida sem horário não mostra o botão', (tester) async {
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onUnschedule: () {}),
      );
      expect(find.byKey(button), findsNothing);
      expect(find.text('Sem horário'), findsOneWidget);
    });

    testWidgets('partida em andamento não mostra o botão', (tester) async {
      final match = scheduledElsewhere(
        status: TournamentMatchStatus.inProgress,
      );
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onUnschedule: () {}),
      );
      expect(find.byKey(button), findsNothing);
    });

    testWidgets('sem quem remova o horário, o botão não aparece', (
      tester,
    ) async {
      final match = scheduledElsewhere();
      await _pump(tester, _panel(matches: [match], selected: match));
      expect(find.byKey(button), findsNothing);
    });

    testWidgets('trabalhando, o botão fica travado', (tester) async {
      var removed = 0;
      final match = scheduledElsewhere();
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          busy: true,
          onUnschedule: () => removed++,
        ),
      );
      await tester.tap(find.byKey(button));
      expect(removed, 0);
    });

    testWidgets('com horário as quadras não aparecem, só o botão', (
      tester,
    ) async {
      final changes = <String?>[];
      final match = scheduledElsewhere();
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          onCourtChange: changes.add,
          onUnschedule: () {},
        ),
      );
      expect(
        find.byKey(const ValueKey('schedule-grid-queue-court-picker')),
        findsNothing,
      );
      expect(find.byKey(button), findsOneWidget);
    });

    testWidgets('sem horário as quadras seguem lá, sem o botão', (
      tester,
    ) async {
      final changes = <String?>[];
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          onCourtChange: changes.add,
          onUnschedule: () {},
        ),
      );
      expect(find.byKey(button), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('schedule-grid-queue-court-Q1')),
      );
      expect(changes, ['Q1']);
    });
  });

  group('Partida selecionada — também jogam', () {
    const section = ValueKey('schedule-grid-queue-related');

    testWidgets('lista os outros jogos com horário, título e quem está', (
      tester,
    ) async {
      final match = _match(id: 'm1', matchNumber: 3);
      final scheduled = _match(
        id: 'm7',
        matchNumber: 7,
        courtId: 'Q2',
        scheduleTime: _at(16, 10),
        dayKey: _day,
      );
      final open = _match(id: 'm9', matchNumber: 9, teamBId: '');
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          related: [
            ScheduleGridRelatedMatch(
              match: scheduled,
              sharedNames: const ['Igor', 'João'],
            ),
            ScheduleGridRelatedMatch(
              match: open,
              sharedNames: const ['Igor Souza / João Reis'],
            ),
          ],
        ),
      );

      expect(find.byKey(section), findsOneWidget);
      expect(find.text('TAMBÉM JOGAM'), findsOneWidget);

      final first =
          find.byKey(const ValueKey('schedule-grid-queue-related-m7'));
      expect(
        find.descendant(
            of: first, matching: find.text('16/06 · 10:00 · Quadra 2')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: first,
          matching:
              find.text('Igor Souza / João Reis vs Bruno Lima / Carlos Melo'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: first,
          matching: find.textContaining('Igor, João · #7'),
        ),
        findsOneWidget,
      );

      final second = find.byKey(
        const ValueKey('schedule-grid-queue-related-m9'),
      );
      expect(
        find.descendant(of: second, matching: find.text('Sem horário')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: second,
          matching: find.textContaining('vs Vencedor do jogo 3'),
        ),
        findsOneWidget,
      );

      // A ordem que veio da lógica é a da tela.
      expect(
        tester.getTopLeft(first).dy,
        lessThan(tester.getTopLeft(second).dy),
      );
    });

    testWidgets('sem outros jogos a seção não aparece', (tester) async {
      final match = _match(id: 'm1');
      await _pump(tester, _panel(matches: [match], selected: match));
      expect(find.byKey(section), findsNothing);
      expect(find.text('TAMBÉM JOGAM'), findsNothing);
    });

    testWidgets('sem horário o texto fica apagado; com horário, normal', (
      tester,
    ) async {
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          related: [
            ScheduleGridRelatedMatch(
              match: _match(
                id: 'm7',
                courtId: 'Q1',
                scheduleTime: _at(16, 9),
                dayKey: _day,
              ),
              sharedNames: const ['Igor'],
            ),
            ScheduleGridRelatedMatch(
              match: _match(id: 'm9'),
              sharedNames: const ['Igor'],
            ),
          ],
        ),
      );
      final scheduledColor = tester
          .widget<Text>(find.text('16/06 · 09:00 · Quadra 1'))
          .style
          ?.color;
      final openColor = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('schedule-grid-queue-related-m9')),
              matching: find.text('Sem horário'),
            ),
          )
          .style
          ?.color;
      expect(scheduledColor, isNot(openColor));
    });

    testWidgets('convive com quadra e "Remover horário" sem mudar nada', (
      tester,
    ) async {
      final changes = <String?>[];
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          onCourtChange: changes.add,
          onUnschedule: () {},
          related: [
            ScheduleGridRelatedMatch(
              match: _match(id: 'm7', matchNumber: 7),
              sharedNames: const ['Igor'],
            ),
          ],
        ),
      );

      expect(find.byKey(section), findsOneWidget);
      expect(
        find.byKey(const ValueKey('schedule-grid-queue-court-picker')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('schedule-grid-queue-unschedule')),
        findsNothing,
      );
      await tester
          .tap(find.byKey(const ValueKey('schedule-grid-queue-court-Q2')));
      expect(changes, ['Q2']);
    });

    testWidgets('a seção não aparece sem partida selecionada', (tester) async {
      await _pump(
        tester,
        _panel(
          matches: [_match(id: 'm1')],
          related: [
            ScheduleGridRelatedMatch(
              match: _match(id: 'm7'),
              sharedNames: const ['Igor'],
            ),
          ],
        ),
      );
      expect(find.byKey(section), findsNothing);
    });
  });

  group('Partida selecionada — ver jogos', () {
    const focusA = ValueKey('schedule-grid-queue-focus-a');
    const focusB = ValueKey('schedule-grid-queue-focus-b');

    testWidgets('cada equipe ganha "Ver jogos", que avisa qual foi', (
      tester,
    ) async {
      final focused = <String>[];
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onFocusTeam: focused.add),
      );

      expect(find.text('Ver jogos'), findsNWidgets(2));
      await tester.tap(find.byKey(focusA));
      await tester.tap(find.byKey(focusB));
      expect(focused, ['a', 'b']);
    });

    testWidgets('o botão diz de quem são os jogos para o leitor de tela', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onFocusTeam: (_) {}),
      );
      expect(
        find.bySemanticsLabel('Ver os jogos de Igor Souza / João Reis'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('lado ainda em aberto não tem "Ver jogos"', (tester) async {
      final match = _match(id: 'm1', teamBId: '');
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onFocusTeam: (_) {}),
      );
      expect(find.byKey(focusA), findsOneWidget);
      expect(find.text('Ver jogos'), findsOneWidget);
    });

    testWidgets('rodada KOTC não tem "Ver jogos"', (tester) async {
      final match = _match(
        id: 'k1',
        matchType: 'koc round',
        teamAId: '',
        teamBId: '',
      );
      await _pump(
        tester,
        _panel(matches: [match], selected: match, onFocusTeam: (_) {}),
      );
      expect(find.text('Ver jogos'), findsNothing);
    });

    testWidgets('sem quem filtre, o botão não aparece', (tester) async {
      final match = _match(id: 'm1');
      await _pump(tester, _panel(matches: [match], selected: match));
      expect(find.text('Ver jogos'), findsNothing);
    });

    testWidgets('não mexe em quadra, também jogam nem seleção', (
      tester,
    ) async {
      final focused = <String>[];
      final changes = <String?>[];
      var dismissed = false;
      final match = _match(id: 'm1');
      await _pump(
        tester,
        _panel(
          matches: [match],
          selected: match,
          onFocusTeam: focused.add,
          onCourtChange: changes.add,
          onDismiss: () => dismissed = true,
          related: [
            ScheduleGridRelatedMatch(
              match: _match(id: 'm7', matchNumber: 7),
              sharedNames: const ['Igor'],
            ),
          ],
        ),
      );

      await tester.tap(find.byKey(focusA));
      expect(focused, ['a']);
      expect(changes, isEmpty);
      expect(dismissed, isFalse);
      expect(find.text('PARTIDA SELECIONADA'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('schedule-grid-queue-related')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('schedule-grid-queue-court-picker')),
        findsOneWidget,
      );
    });

    testWidgets('fila recortada e vazia diz "neste filtro"', (tester) async {
      await _pump(tester, _panel(matches: const [], filtered: true));
      expect(find.text('Nenhuma partida neste filtro'), findsOneWidget);
    });
  });

  group('ScheduleGridTeamFilterChip', () {
    testWidgets('mostra a equipe em foco e tira o filtro no toque', (
      tester,
    ) async {
      var cleared = 0;
      await _pump(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: ScheduleGridTeamFilterChip(
            teamLabel: 'Igor Souza / João Reis',
            onClear: () => cleared++,
          ),
        ),
      );
      expect(find.text('Jogos de Igor Souza / João Reis'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('schedule-grid-team-filter')));
      expect(cleared, 1);
    });
  });

  group('ScheduleGridBody com a fila', () {
    group('mesmos atletas da partida selecionada', () {
      TournamentMatch at(String id, String courtId) => _match(
            id: id,
            courtId: courtId,
            scheduleTime: _at(16, 7, 30),
            dayKey: _day,
          );

      Future<void> pumpGrid(
        WidgetTester tester, {
        Set<String> related = const {},
        Set<String> dimmed = const {},
        ValueChanged<TournamentMatch>? onMatchTap,
      }) async {
        await _pump(
          tester,
          SizedBox(
            height: 700,
            child: _body(
              matchesByCourt: {
                'Q1': [at('rel', 'Q1')],
                'Q2': [at('other', 'Q2')],
              },
              relatedMatchIds: related,
              dimmedMatchIds: dimmed,
              onMatchTap: onMatchTap,
              onDrop: (_, __, ___) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('o jogo relacionado ganha o contorno tracejado', (
        tester,
      ) async {
        await pumpGrid(tester, related: const {'rel'});

        final outline = find.byKey(
          const ValueKey('schedule-grid-card-related-rel'),
        );
        expect(outline, findsOneWidget);
        expect(
          find.descendant(
            of: outline,
            matching: find.byKey(const ValueKey('schedule-grid-card-rel')),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('schedule-grid-card-related-other')),
          findsNothing,
        );

        final paint = tester.widget<CustomPaint>(
          find
              .descendant(of: outline, matching: find.byType(CustomPaint))
              .first,
        );
        final painter =
            paint.foregroundPainter! as ScheduleGridDashedOutlinePainter;
        final colors = tester.element(outline).themeColors;
        expect(painter.color, colors.onSurface);
        expect(ScheduleGridDashedOutlinePainter.strokeWidth, 2);
        expect(
          outline,
          // Tracejado: o contorno sai em vários pedaços na cor do texto.
          paints
            ..something((method, args) {
              if (method != #drawPath) return false;
              final paint = args[1] as Paint;
              return paint.style == PaintingStyle.stroke &&
                  paint.color.toARGB32() == colors.onSurface.toARGB32() &&
                  paint.strokeWidth == 2;
            }),
        );
      });

      testWidgets('sem partida selecionada nada fica contornado', (
        tester,
      ) async {
        await pumpGrid(tester);
        expect(
          find.byWidgetPredicate((w) => w is ScheduleGridRelatedOutline),
          findsNothing,
        );
      });

      testWidgets('relacionado fora do "Ver jogos" fica aceso e contornado', (
        tester,
      ) async {
        await pumpGrid(
          tester,
          related: const {'rel'},
          dimmed: const {'rel', 'other'},
        );
        expect(
          find.byKey(const ValueKey('schedule-grid-card-related-rel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('schedule-grid-card-dimmed-rel')),
          findsNothing,
        );
        // O resto do filtro continua apagado.
        expect(
          find.byKey(const ValueKey('schedule-grid-card-dimmed-other')),
          findsOneWidget,
        );
      });

      testWidgets('o card contornado segue tocável', (tester) async {
        TournamentMatch? tapped;
        await pumpGrid(
          tester,
          related: const {'rel'},
          onMatchTap: (m) => tapped = m,
        );
        await tester.tap(find.byKey(const ValueKey('schedule-grid-card-rel')));
        expect(tapped?.id, 'rel');
      });
    });

    testWidgets('fora do "Ver jogos" o card fica apagado e segue tocável', (
      tester,
    ) async {
      TournamentMatch? tapped;
      final inScope = _match(
        id: 'in',
        courtId: 'Q1',
        scheduleTime: _at(16, 7, 30),
        dayKey: _day,
      );
      final outOfScope = _match(
        id: 'out',
        courtId: 'Q2',
        scheduleTime: _at(16, 7, 30),
        dayKey: _day,
      );
      await _pump(
        tester,
        SizedBox(
          height: 700,
          child: _body(
            matchesByCourt: {
              'Q1': [inScope],
              'Q2': [outOfScope],
            },
            dimmedMatchIds: const {'out'},
            onMatchTap: (m) => tapped = m,
            onDrop: (_, __, ___) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dimmed =
          find.byKey(const ValueKey('schedule-grid-card-dimmed-out'));
      expect(dimmed, findsOneWidget);
      expect(tester.widget<Opacity>(dimmed).opacity, 0.4);
      expect(
        find.byKey(const ValueKey('schedule-grid-card-dimmed-in')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('schedule-grid-card-out')));
      expect(tapped?.id, 'out');
    });

    testWidgets('arrastar da fila até a borda de baixo rola a grade', (
      tester,
    ) async {
      final position = ValueNotifier<Offset?>(null);
      addTearDown(position.dispose);
      await _pump(
        tester,
        SizedBox(
          height: 500,
          child: _body(
            externalDragging: true,
            externalDragPosition: position,
            onDrop: (_, __, ___) async {},
          ),
        ),
      );
      final before = _gridScrollOffset(tester);

      position.value = _nearBottomEdge(tester);
      await tester.pump(const Duration(milliseconds: 200));
      final during = _gridScrollOffset(tester);
      expect(during, greaterThan(before));

      // Soltou (ou cancelou): a rolagem para na hora.
      position.value = null;
      await tester.pump(const Duration(milliseconds: 200));
      expect(_gridScrollOffset(tester), during);
    });

    testWidgets('arrastar da fila no meio da grade não rola', (tester) async {
      final position = ValueNotifier<Offset?>(null);
      addTearDown(position.dispose);
      await _pump(
        tester,
        SizedBox(
          height: 500,
          child: _body(
            externalDragging: true,
            externalDragPosition: position,
            onDrop: (_, __, ___) async {},
          ),
        ),
      );
      final before = _gridScrollOffset(tester);
      final rect = tester.getRect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      position.value = rect.center;
      await tester.pump(const Duration(milliseconds: 200));
      expect(_gridScrollOffset(tester), before);
      position.value = null;
    });

    testWidgets('arrastar um card da grade até a borda continua rolando', (
      tester,
    ) async {
      final card = _match(
        id: 'g1',
        courtId: 'Q1',
        scheduleTime: _at(16, 7, 30),
        dayKey: _day,
      );
      await _pump(
        tester,
        SizedBox(
          height: 500,
          child: _body(
            matchesByCourt: {
              'Q1': [card],
            },
            onDrop: (_, __, ___) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final before = _gridScrollOffset(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('schedule-grid-card-g1'))),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await gesture.moveTo(_nearBottomEdge(tester));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_gridScrollOffset(tester), greaterThan(before));

      await gesture.up();
      await tester.pumpAndSettle();
    });
    testWidgets('sem partida escolhida, o horário da grade não agenda', (
      tester,
    ) async {
      await _pump(
        tester,
        SizedBox(height: 700, child: _body(onDrop: (_, __, ___) async {})),
      );
      expect(find.byKey(const ValueKey('schedule-grid-slot-Q1-07:30')),
          findsNothing);
    });

    testWidgets('com partida escolhida, tocar no horário agenda ali', (
      tester,
    ) async {
      final armed = _match(id: 'm1');
      String? court;
      DateTime? start;
      await _pump(
        tester,
        SizedBox(
          height: 700,
          child: _body(
            armed: armed,
            onDrop: (match, courtId, slotStart) async {
              court = courtId;
              start = slotStart;
            },
          ),
        ),
      );

      await tester
          .tap(find.byKey(const ValueKey('schedule-grid-slot-Q2-07:30')));
      await tester.pump();
      expect(court, 'Q2');
      expect(ScheduleGridLogic.timeLabel(start!), '07:30');
    });

    testWidgets('arrastar da fila até a grade agenda no horário solto', (
      tester,
    ) async {
      final match = _match(id: 'm1', matchNumber: 3);
      var dragging = false;
      String? court;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 560,
                height: 700,
                child: _body(
                  externalDragging: dragging,
                  onDrop: (_, courtId, __) async => court = courtId,
                ),
              ),
              SizedBox(
                width: 300,
                child: ScheduleGridQueueItem(
                  entry: ScheduleGridQueueEntry(
                    match: match,
                    sideA: const ScheduleGridCardSide(
                      label: 'Igor / João',
                      players: [],
                      pending: false,
                    ),
                    sideB: const ScheduleGridCardSide(
                      label: 'Bruno / Carlos',
                      players: [],
                      pending: false,
                    ),
                  ),
                  selected: false,
                  onTap: () {},
                  onDragStarted: () => setState(() => dragging = true),
                  onDragEnded: () => setState(() => dragging = false),
                ),
              ),
            ],
          ),
        ),
      );

      final from = tester.getCenter(
        find.byKey(const ValueKey('schedule-grid-queue-item-m1')),
      );
      // Meio da coluna da Quadra 1, no primeiro slot.
      final to = Offset(ScheduleGridLogic.timeColumnWidth + 100, 60);
      final gesture = await tester.startGesture(from);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await gesture.moveTo(to);
      await tester.pump();
      await gesture.moveTo(to + const Offset(0, 2));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(court, 'Q1');
      expect(dragging, isFalse);
    });
  });
}
