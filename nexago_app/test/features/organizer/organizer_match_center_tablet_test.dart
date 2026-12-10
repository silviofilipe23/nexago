import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/organizer/domain/category_ops/category_ops_models.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/match_ops_models.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/match_ops_providers.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/organizer_match_center_tablet_layout.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/organizer_match_court_assign.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_match_card_logic.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_match_tablet_card.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

TournamentMatch _match({
  String id = 'm1',
  String status = TournamentMatchStatus.scheduled,
  String courtId = '',
  DateTime? scheduleTime,
  String queueStatus = '',
  String resultA = '',
  String resultB = '',
  int? currentSetIndex,
  List<TournamentMatchSet> sets = const [],
  String teamA = 'Gustavo Lima / Rodrigo Alves',
  String teamB = 'Henrique / Caio',
}) {
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: 'MASC OPEN',
    round: 1,
    matchType: 'wb',
    poolId: '',
    teamAId: 'a',
    teamBId: 'b',
    status: status,
    resultA: resultA,
    resultB: resultB,
    isGroupMatch: false,
    matchNumber: 1,
    teamADescription: teamA,
    teamBDescription: teamB,
    courtId: courtId,
    scheduleTime: scheduleTime,
    queueStatus: queueStatus,
    currentSetIndex: currentSetIndex,
    sets: sets,
  );
}

OrganizerMatchRow _row(TournamentMatch match) =>
    OrganizerMatchRow(match: match);

const _courts = [
  TournamentCourt(id: 'c1', name: 'Quadra 1', order: 1),
  TournamentCourt(id: 'c2', name: 'Quadra 2', order: 2),
];

void main() {
  group('regras do card', () {
    test('fase da partida', () {
      expect(
        organizerMatchCardPhaseOf(_row(_match())),
        OrganizerMatchCardPhase.unscheduled,
      );
      expect(
        organizerMatchCardPhaseOf(_row(_match(courtId: 'c1'))),
        OrganizerMatchCardPhase.scheduled,
      );
      expect(
        organizerMatchCardPhaseOf(
          _row(_match(courtId: 'c1', queueStatus: 'on_court')),
        ),
        OrganizerMatchCardPhase.onCourt,
      );
      expect(
        organizerMatchCardPhaseOf(
          _row(_match(status: TournamentMatchStatus.inProgress)),
        ),
        OrganizerMatchCardPhase.live,
      );
      expect(
        organizerMatchCardPhaseOf(
          _row(_match(status: TournamentMatchStatus.completed)),
        ),
        OrganizerMatchCardPhase.finished,
      );
    });

    test('primeiro nome de cada jogador, ou o rótulo da dupla', () {
      expect(
        organizerMatchTeamFirstNames(
          organizerMatchPlayersFromLabel('Gustavo Lima / Rodrigo Alves'),
          fallback: 'x',
        ),
        'Gustavo & Rodrigo',
      );
      expect(
        organizerMatchTeamFirstNames(
          organizerMatchPlayersFromLabel('Solo'),
          fallback: 'x',
        ),
        'Solo',
      );
      expect(
        organizerMatchTeamFirstNames(
          organizerMatchPlayersFromLabel(''),
          fallback: 'A definir',
        ),
        'A definir',
      );
    });

    test('placar em destaque: pontos do set ao vivo, sets na encerrada', () {
      const sets = [
        TournamentMatchSet(a: 21, b: 17),
        TournamentMatchSet(a: 12, b: 10),
      ];
      expect(
        organizerMatchHeadlineScore(
          _row(
            _match(
              status: TournamentMatchStatus.inProgress,
              currentSetIndex: 1,
              sets: sets,
            ),
          ),
        ),
        (12, 10),
      );
      expect(
        organizerMatchHeadlineScore(
          _row(
            _match(
              status: TournamentMatchStatus.completed,
              sets: const [
                TournamentMatchSet(a: 21, b: 17),
                TournamentMatchSet(a: 21, b: 19),
              ],
            ),
          ),
        ),
        (2, 0),
      );
      expect(organizerMatchHeadlineScore(_row(_match())), isNull);
      expect(
        organizerMatchHeadlineScore(
          _row(_match(courtId: 'c1', queueStatus: 'on_court')),
        ),
        isNull,
      );
    });

    test('rótulo curto da quadra', () {
      String short(String name) => organizerCourtShortLabel(
            TournamentCourt(id: 'id', name: name, order: 0),
          );
      expect(short('Quadra 2'), 'Q2');
      expect(short('quadra3'), 'Q3');
      expect(short('Q4'), 'Q4');
      expect(short('5'), 'Q5');
      expect(short('Central'), 'Central');
    });
  });

  group('layout escolhido pela janela', () {
    test('tablet em pé e deitado usa o layout de tablet', () {
      expect(OrganizerMatchCenterTabletLayout.appliesTo(const Size(768, 1024)),
          isTrue);
      expect(OrganizerMatchCenterTabletLayout.appliesTo(const Size(1366, 1024)),
          isTrue);
    });

    test('celular, mesmo deitado, fica no layout atual', () {
      expect(OrganizerMatchCenterTabletLayout.appliesTo(const Size(390, 844)),
          isFalse);
      expect(OrganizerMatchCenterTabletLayout.appliesTo(const Size(844, 390)),
          isFalse);
    });
  });

  group('OrganizerMatchTabletCard', () {
    Future<void> pumpCard(WidgetTester tester, Widget card) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(width: 760, child: card),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('a programar: capa, sem quadra e atalhos de quadra',
        (tester) async {
      final assigned = <String>[];
      var opened = 0;
      await pumpCard(
        tester,
        OrganizerMatchTabletCard(
          row: _row(_match()),
          courts: _courts,
          onOpen: () => opened++,
          onAssignCourt: assigned.add,
        ),
      );

      expect(find.text('#1'), findsOneWidget);
      expect(find.text('Gustavo & Rodrigo'), findsOneWidget);
      expect(find.text('Henrique & Caio'), findsOneWidget);
      expect(find.text('VS'), findsOneWidget);
      // O VS é um círculo de 40, não uma faixa do tamanho da capa.
      expect(
        tester.getSize(find.byKey(const ValueKey('match-versus-badge'))),
        const Size(40, 40),
      );
      expect(find.text('Sem quadra'), findsOneWidget);
      expect(find.text('A programar'), findsOneWidget);

      await tester.tap(find.text('Q2'));
      expect(assigned, ['c2']);

      await tester.tap(find.text('Definir quadra'));
      expect(opened, 1);
    });

    testWidgets('gravando a quadra, os atalhos ficam desligados',
        (tester) async {
      final assigned = <String>[];
      await pumpCard(
        tester,
        OrganizerMatchTabletCard(
          row: _row(_match()),
          courts: _courts,
          assigningCourt: true,
          onOpen: () {},
          onAssignCourt: assigned.add,
        ),
      );

      await tester.tap(find.text('Q1'));
      expect(assigned, isEmpty);
    });

    testWidgets('sem atalho de quadra, só "Definir quadra"', (tester) async {
      await pumpCard(
        tester,
        OrganizerMatchTabletCard(
          row: _row(_match()),
          courts: _courts,
          onOpen: () {},
        ),
      );

      expect(find.text('Q1'), findsNothing);
      expect(find.text('Definir quadra'), findsOneWidget);
    });

    testWidgets('agendada com quadra: nome da quadra, horário e check-in',
        (tester) async {
      var opened = 0;
      await pumpCard(
        tester,
        OrganizerMatchTabletCard(
          row: _row(
            _match(
              courtId: 'c1',
              scheduleTime: DateTime.utc(2026, 6, 16, 12, 50),
            ),
          ),
          courts: _courts,
          onOpen: () => opened++,
          onAssignCourt: (_) {},
        ),
      );

      expect(find.text('Quadra 1'), findsOneWidget);
      expect(find.text('Q1'), findsNothing);
      await tester.tap(find.text('Check-in'));
      expect(opened, 1);
    });

    testWidgets('ao vivo: placar no meio e selo AO VIVO', (tester) async {
      await pumpCard(
        tester,
        OrganizerMatchTabletCard(
          row: _row(
            _match(
              status: TournamentMatchStatus.inProgress,
              courtId: 'c1',
              currentSetIndex: 0,
              sets: const [TournamentMatchSet(a: 12, b: 10)],
            ),
          ),
          courts: _courts,
          onOpen: () {},
        ),
      );

      expect(find.text('12 – 10'), findsOneWidget);
      final badge =
          tester.getSize(find.byKey(const ValueKey('match-versus-badge')));
      expect(badge.height, 40);
      expect(badge.width, lessThan(200));
      expect(find.text('VS'), findsNothing);
      expect(find.text('AO VIVO'), findsOneWidget);
    });

    testWidgets('encerrada: sets vencidos e selo ENCERRADA', (tester) async {
      await pumpCard(
        tester,
        OrganizerMatchTabletCard(
          row: _row(
            _match(
              status: TournamentMatchStatus.completed,
              courtId: 'c1',
              sets: const [
                TournamentMatchSet(a: 21, b: 14),
                TournamentMatchSet(a: 21, b: 18),
              ],
            ),
          ),
          courts: _courts,
          onOpen: () {},
        ),
      );

      expect(find.text('2 – 0'), findsOneWidget);
      expect(find.text('ENCERRADA'), findsOneWidget);
      expect(find.text('Encerrada'), findsOneWidget);
    });

    testWidgets('jogador sem foto mostra as iniciais', (tester) async {
      await pumpCard(
        tester,
        OrganizerMatchTabletCard(
          row: _row(_match()),
          onOpen: () {},
        ),
      );

      expect(
        find.text(
          const OrganizerCategoryPlayerInfo(uid: 'x', name: 'Gustavo Lima')
              .initials,
        ),
        findsOneWidget,
      );
    });
  });

  group('OrganizerMatchCenterTabletLayout', () {
    testWidgets('cabeçalho, filtros e seções', (tester) async {
      tester.view.physicalSize = const Size(1024, 1366);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final calls = <String>[];
      OrganizerMatchCenterFilter? filter;
      String? category;
      final upcoming = [
        _row(_match(id: 'u1')),
        _row(_match(id: 'u2')),
      ];
      final live = [
        _row(_match(id: 'l1', status: TournamentMatchStatus.inProgress)),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: OrganizerMatchCenterTabletLayout(
              eyebrow: 'Qualify Seed · Dia 1',
              filter: OrganizerMatchCenterFilter.all,
              totalCount: 3,
              liveCount: 1,
              onCourtCount: 0,
              onFilter: (f) => filter = f,
              categories: const [('masc', 'MASC Open Masculino')],
              selectedCategory: '',
              onCategory: (id) => category = id,
              sections: OrganizerMatchCenterSections(
                live: live,
                upcoming: upcoming,
              ),
              cardBuilder: (row, section) =>
                  Text('card ${row.match.id} ${section.name}'),
              onBack: () => calls.add('back'),
              onQueue: () => calls.add('queue'),
              onSchedule: () => calls.add('schedule'),
              onInsights: () => calls.add('insights'),
            ),
          ),
        ),
      );

      expect(find.text('QUALIFY SEED · DIA 1'), findsOneWidget);
      expect(find.text('Central de partidas'), findsOneWidget);
      expect(find.text('ACONTECENDO AGORA'), findsOneWidget);
      expect(find.text('1 ao vivo'), findsOneWidget);
      expect(find.text('A SEGUIR · PRÓXIMAS A ENTRAR'), findsOneWidget);
      expect(find.text('2 partidas na fila'), findsOneWidget);
      expect(find.text('ENCERRADAS'), findsNothing);
      expect(find.text('card l1 live'), findsOneWidget);
      expect(find.text('card u2 upcoming'), findsOneWidget);

      await tester.tap(find.text('Fila'));
      await tester.tap(find.text('Programação'));
      await tester.tap(find.byTooltip('Voltar'));
      await tester.tap(find.byTooltip('Mais opções'));
      expect(calls, ['queue', 'schedule', 'back', 'insights']);

      await tester.tap(find.text('Ao vivo'));
      expect(filter, OrganizerMatchCenterFilter.live);
      await tester.tap(find.text('MASC Open Masculino'));
      expect(category, 'masc');
    });

    testWidgets('sem partidas mostra o vazio', (tester) async {
      tester.view.physicalSize = const Size(1024, 1366);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: OrganizerMatchCenterTabletLayout(
              eyebrow: 'Torneio · Dia 1',
              filter: OrganizerMatchCenterFilter.all,
              totalCount: 0,
              liveCount: 0,
              onCourtCount: 0,
              onFilter: (_) {},
              categories: const [],
              selectedCategory: '',
              onCategory: (_) {},
              sections: const OrganizerMatchCenterSections(),
              cardBuilder: (row, _) => const SizedBox(),
              onBack: () {},
              onQueue: () {},
              onSchedule: () {},
              onInsights: () {},
            ),
          ),
        ),
      );

      expect(find.text('Nenhuma partida encontrada.'), findsOneWidget);
      expect(find.text('Todas'), findsNothing);
    });
  });
}
