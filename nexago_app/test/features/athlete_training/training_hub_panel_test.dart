import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_charge_entry.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/homework_progress.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/athlete_training/domain/training_plans.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/homework_progress_repository.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/training_centers_repository.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_hub_page.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/training_hub_panel_widgets.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/training_hub_tiles.dart';
import 'package:nexago_app/features/messages/application/messages_providers.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_availability_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_evaluations_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_lesson_plans_providers.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_evaluations.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';

import 'training_origin_test.dart' show centerResponse;

// Qua 21/10/2026 12:00 em São Paulo.
final _now = DateTime.utc(2026, 10, 21, 15);

ClassAgendaEntry _class(String id, String date, {String? mark, String? rsvp}) =>
    ClassAgendaEntry(
      sessionId: id,
      arenaId: 'a1',
      arenaName: 'Arena Beira-Mar',
      classId: 'c1',
      className: 'Intermediário B',
      teacherName: 'Thiago Alves',
      courtName: 'Quadra 3',
      date: date,
      startTime: '19:00',
      endTime: '20:30',
      startAt: null,
      status: 'scheduled',
      role: 'student',
      kind: 'regular',
      myMark: mark,
      myRsvp: rsvp,
    );

PrivateLesson _private(String id, String uid, String name, int day) =>
    PrivateLesson(
      id: id,
      professorUid: uid,
      professorName: name,
      athleteId: 'me',
      athleteName: 'Eu',
      startAt: DateTime.utc(2026, 10, day, 12),
      endAt: DateTime.utc(2026, 10, day, 13),
      durationMin: 60,
      status: PrivateLessonStatus.confirmed,
    );

const _plans = MyTrainingPlans(
  arenaPlans: [
    ArenaTrainingPlan(
      enrollmentId: 'ae1',
      arenaId: 'a1',
      arenaName: 'Arena Beira-Mar',
      planName: 'Pacote 8 aulas',
      kind: 'package',
      priceReais: 260,
      credits: 8,
      creditsLeft: 3,
      expiresOn: '2026-10-31',
      slots: [
        ArenaPlanSlot(
          classId: 'c1',
          className: 'Intermediário B',
          weekday: 3,
          startTime: '19:00',
        ),
      ],
    ),
  ],
  professorPlans: [
    ProfessorTrainingPlan(
      professorUid: 'pm',
      professorName: 'Paula Menezes',
      kind: 'monthly',
      recurringReais: 1480.5,
    ),
  ],
);

const _credit = ClassMakeupCredit(
  creditId: 'cr1',
  arenaId: 'a1',
  arenaName: 'Arena Beira-Mar',
  classId: 'c1',
  className: 'Intermediário B',
  level: '',
  sourceDate: '2026-10-07',
  expiresOn: '2026-11-21',
);

const _charge = ClassChargeEntry(
  chargeId: 'ch1',
  arenaId: 'a1',
  arenaName: 'Arena Beira-Mar',
  description: 'outubro',
  amountReais: 260,
  dueDate: '2026-10-25',
  overdue: false,
  payment: 'online',
);

final _views = [
  const LessonPlanView(
    id: 'v1',
    planId: 'ta_session_s1',
    professorName: 'Thiago Alves',
    lessonTitle: 'Intermediário B',
    date: '2026-10-21',
    myFocus: 'Saque viagem e recepção em deslocamento',
  ),
  LessonPlanView(
    id: 'v2',
    planId: 'ta_session_p3',
    professorName: 'Thiago Alves',
    lessonTitle: 'Treino de recepção',
    date: '2026-10-20',
    feedback: LessonViewFeedback(
      text: 'Bom treino',
      sentAt: _now.subtract(const Duration(hours: 2)),
      homework: const LessonHomework(
        name: 'Manchete na parede',
        detail: '3 séries de 20',
      ),
    ),
  ),
];

const _evaluation = ProfessorEvaluation(
  id: 'ev1',
  professorUid: 'ta',
  athleteId: 'me',
  period: '2026-09',
  sport: kEvaluationDefaultSport,
  scores: {},
  overall: 7.8,
  previousOverall: 7.4,
  status: ProfessorEvaluationStatus.sent,
);

class _FakeCenters implements TrainingCentersRepository {
  @override
  Future<MyTrainingCentersData> fetch() async => MyTrainingCentersData(
    centers: trainingCentersFromResponse(centerResponse()),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeHomework implements HomeworkProgressRepository {
  final saves = <(String, int)>[];

  @override
  Future<void> save({required String viewId, required int setsDone}) async =>
      saves.add((viewId, setsDone));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _stub(String label) => Scaffold(body: Center(child: Text(label)));

Future<void> _pump(
  WidgetTester tester, {
  String? rsvp,
  Size size = const Size(400, 3200),
  double textScale = 1,
  bool light = false,
  _FakeHomework? homework,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final router = GoRouter(
    initialLocation: AppRoutes.athleteTrainings,
    routes: [
      GoRoute(
        path: AppRoutes.athleteTrainings,
        name: AppRouteNames.athleteTrainings,
        builder: (_, _) => const AthleteTrainingHubPage(),
        routes: [
          GoRoute(
            path: 'avaliar/:key',
            name: AppRouteNames.athleteTrainingReview,
            builder: (_, s) => _stub('nota ${s.uri.queryParameters['n']}'),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        professorLinksClockProvider.overrideWithValue(() => _now),
        myClassAgendaProvider.overrideWith(
          (ref) async => [
            _class('p1', '2026-10-06', mark: 'present'),
            _class('p2', '2026-10-13', mark: 'present'),
            _class('p3', '2026-10-20', mark: 'present'),
            _class('s1', '2026-10-21', rsvp: rsvp),
            _class('s2', '2026-10-28'),
          ],
        ),
        athleteTrainingClassHistoryProvider.overrideWith(
          (ref) async => const [],
        ),
        athletePrivateLessonsProvider.overrideWith(
          (ref) => Stream.value([
            _private('l1', 'pm', 'Paula Menezes', 24),
            _private('l2', 'rc', 'Rui Castro', 25),
          ]),
        ),
        athleteLessonPlanViewsProvider.overrideWith(
          (ref) => Stream.value(_views),
        ),
        homeworkProgressProvider.overrideWith(
          (ref, id) => Stream.value(const HomeworkProgress()),
        ),
        homeworkProgressRepositoryProvider.overrideWithValue(
          homework ?? _FakeHomework(),
        ),
        receivedEvaluationsProvider.overrideWith(
          (ref) => Stream.value(const [_evaluation]),
        ),
        myProfessorsProvider.overrideWith((ref) async => const []),
        myClassReviewsProvider.overrideWith((ref) => Stream.value(const [])),
        myClassChargesProvider.overrideWith((ref) async => const [_charge]),
        athleteTrainingPlansProvider.overrideWith((ref) async => _plans),
        athleteClassCreditsProvider.overrideWith(
          (ref) async => const [_credit],
        ),
        trainingCentersRepositoryProvider.overrideWithValue(_FakeCenters()),
        unreadMessagesCountProvider.overrideWith((ref) => 2),
      ],
      child: MaterialApp.router(
        theme: light ? AppTheme.light : AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

Finder _key(String key) => find.byKey(Key(key));

String _heroId(WidgetTester tester) =>
    tester.widget<TrainingHeroCard>(find.byType(TrainingHeroCard)).training.id;

Color? _heroColor(WidgetTester tester) =>
    (tester.widget<AnimatedContainer>(_key('training-next-card')).decoration!
            as BoxDecoration)
        .color;

void main() {
  setUpAll(() async {
    await initializeNexagoEventTimezone();
  });

  group('seletor de vínculos', () {
    testWidgets('filtra pelo vínculo, não pela origem', (tester) async {
      await _pump(tester);
      expect(_heroId(tester), 's1');
      expect(_key('training-stat-streak'), findsOneWidget);

      // Rui e Paula são os dois particulares: só o Rui fica.
      await _tap(tester, 'training-hub-filter-private-rc');
      expect(_heroId(tester), 'l2');
      expect(_key('training-hub-link-private-rc'), findsOneWidget);
      expect(_key('training-hub-link-private-pm'), findsNothing);
      expect(_key('training-hub-plan-pm'), findsNothing);
      expect(find.byType(TrainingDayCard), findsNothing);
      // Sem origem conhecida: só em "Todos".
      expect(_key('training-stat-streak'), findsNothing);
      expect(_key('training-hub-homework'), findsNothing);
      // Da arena: não é deste vínculo.
      expect(_key('training-hub-credits'), findsNothing);
      expect(_key('training-hub-charges'), findsNothing);

      await _tap(tester, 'training-hub-filter-arena-ae1');
      expect(_heroId(tester), 's1');
      expect(_key('training-hub-row-s2'), findsOneWidget);
      expect(_key('training-hub-row-l1'), findsNothing);
      expect(_key('training-hub-credits'), findsOneWidget);
      expect(_key('training-hub-charges'), findsOneWidget);

      // Tocar no escolhido volta para todos.
      await _tap(tester, 'training-hub-filter-arena-ae1');
      expect(_key('training-hub-link-private-pm'), findsOneWidget);
      expect(_key('training-stat-streak'), findsOneWidget);
    });
  });

  group('próximo treino', () {
    testWidgets('sem resposta: cor da origem e "Confirmar presença"', (
      tester,
    ) async {
      await _pump(tester);
      expect(_heroColor(tester), const Color(0xFFFF6A1A));
      expect(find.text('até 20:30 · ARENA'), findsOneWidget);
      expect(_key('training-presence-confirm'), findsOneWidget);
      expect(_key('training-next-primary'), findsOneWidget);
    });

    testWidgets('confirmado: superfície do tema e "Presença confirmada"', (
      tester,
    ) async {
      await _pump(tester, rsvp: 'going');
      expect(_heroColor(tester), isNot(const Color(0xFFFF6A1A)));
      expect(find.text('Presença confirmada'), findsOneWidget);
      expect(_key('training-presence-confirm'), findsNothing);
    });

    testWidgets('particular não tem presença: a ação é "Detalhes"', (
      tester,
    ) async {
      await _pump(tester);
      await _tap(tester, 'training-hub-filter-private-pm');
      expect(_key('training-presence-confirm'), findsNothing);
      expect(
        tester.getSize(_key('training-next-primary')).height,
        greaterThanOrEqualTo(52),
      );
    });
  });

  testWidgets('estrela abre a avaliação com a nota marcada', (tester) async {
    await _pump(tester);
    await _tap(tester, 'training-hub-review-star-4');
    expect(find.text('nota 4'), findsOneWidget);
  });

  testWidgets('série da tarefa grava no progresso existente', (tester) async {
    final homework = _FakeHomework();
    await _pump(tester, homework: homework);
    await _tap(tester, 'training-hub-homework-set-1');
    expect(homework.saves, [('v2', 2)]);
  });

  testWidgets('leitor de tela lê os gráficos', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(find.bySemanticsLabel('100% de presença no mês'), findsOneWidget);
    expect(find.bySemanticsLabel('4 treinos no mês'), findsOneWidget);
    handle.dispose();
  });

  for (final (width, scale) in [
    (320.0, 1.3),
    (320.0, 2.0),
    (360.0, 1.0),
    (390.0, 1.3),
    (1024.0, 1.0),
  ]) {
    testWidgets('não estoura em $width com texto $scale×', (tester) async {
      // Um overflow vira exceção e derruba o teste.
      await _pump(
        tester,
        size: Size(width, 12000),
        textScale: scale,
        light: scale > 1,
      );
      expect(_key('training-hub-link-center-ct1'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, 'training-hub-filter-arena-ae1');
      expect(tester.takeException(), isNull);
    });
  }
}
