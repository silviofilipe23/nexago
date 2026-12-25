import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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
import 'package:nexago_app/features/athlete_training/domain/athlete_training.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/class_review.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/athlete_training/domain/training_plans.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_more_page.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/training_more_tiles.dart';
import 'package:nexago_app/features/messages/application/messages_providers.dart';
import 'package:nexago_app/features/messages/domain/messages.dart';
import 'package:nexago_app/features/messages/infrastructure/messages_repository.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_availability_providers.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';

// Sex 25/12/2026 12:00 em São Paulo.
final _now = DateTime.utc(2026, 12, 25, 15);

ClassAgendaEntry _class(String day, {String? mark}) => ClassAgendaEntry(
  sessionId: 's$day',
  arenaId: 'a1',
  arenaName: 'Arena Praia Sul',
  classId: 'c1',
  className: 'Ataque e bloqueio',
  teacherName: 'Rafael Lima',
  courtName: 'Quadra 2',
  date: '2026-12-$day',
  startTime: '08:00',
  endTime: '09:00',
  startAt: null,
  status: 'scheduled',
  role: 'student',
  kind: 'regular',
  myMark: mark,
);

/// Duas presenças na janela de avaliação, uma falta e a aula de amanhã.
final _classes = [
  _class('10', mark: 'absent'),
  _class('21', mark: 'present'),
  _class('22', mark: 'present'),
  _class('26'),
];

final _lesson = PrivateLesson(
  id: 'l1',
  professorUid: 'mc',
  professorName: 'Marina Costa',
  athleteId: 'me',
  athleteName: 'Eu',
  startAt: DateTime.utc(2026, 12, 28, 21, 30),
  endAt: DateTime.utc(2026, 12, 28, 22, 30),
  durationMin: 60,
  status: PrivateLessonStatus.confirmed,
);

const _professors = [
  MyProfessor(professorUid: 'rl', name: 'Rafael Lima'),
  MyProfessor(professorUid: 'mc', name: 'Marina Costa'),
];

const _charge = ClassChargeEntry(
  chargeId: 'ch1',
  arenaId: 'a1',
  arenaName: 'Arena Praia Sul',
  description: 'janeiro',
  amountReais: 280,
  dueDate: '2027-01-05',
  overdue: false,
  payment: 'online',
  invoiceUrl: 'https://pay.example/ch1',
);

const _plans = MyTrainingPlans(
  arenaPlans: [
    ArenaTrainingPlan(
      enrollmentId: 'ae1',
      arenaId: 'a1',
      arenaName: 'Arena Praia Sul',
      planName: 'Mensal',
      kind: 'monthly',
      priceReais: 280,
    ),
  ],
);

const _credit = ClassMakeupCredit(
  creditId: 'cr1',
  arenaId: 'a1',
  arenaName: 'Arena Praia Sul',
  classId: 'c1',
  className: 'Ataque e bloqueio',
  level: '',
  sourceDate: '2026-12-10',
  expiresOn: '2027-01-10',
);

/// Avaliação já dada à aula do dia [day].
ClassReview _review(String day) => ClassReview(
  id: 'r$day',
  key: 'a_s$day',
  origin: TrainingOrigin.arena,
  date: '2026-12-$day',
  title: 'Ataque e bloqueio',
  professorName: 'Rafael Lima',
  placeName: 'Arena Praia Sul',
  scores: const {},
);

class _FakeMessages implements MessagesRepository {
  final opened = <String>[];

  @override
  Future<String> openStudentConversation(String professorUid) async {
    opened.add(professorUid);
    return 'conv-$professorUid';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _stub(String label) => Scaffold(body: Center(child: Text(label)));

Future<GoRouter> _pump(
  WidgetTester tester, {
  List<ClassAgendaEntry>? classes,
  List<PrivateLesson>? lessons,
  List<ClassReview> reviews = const [],
  List<ClassChargeEntry> charges = const [_charge],
  List<MyProfessor> professors = _professors,
  MyTrainingPlans plans = _plans,
  List<ClassMakeupCredit> credits = const [],
  List<TrainingCenterLink> centers = const [],
  _FakeMessages? messages,
  Size size = const Size(390, 1400),
  double textScale = 1,
  bool light = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  GoRoute stub(
    String path,
    String name, [
    String Function(GoRouterState)? of,
  ]) => GoRoute(
    path: path,
    name: name,
    builder: (_, s) => _stub(of?.call(s) ?? name),
  );
  final router = GoRouter(
    initialLocation: AppRoutes.athleteTrainingMore,
    routes: [
      GoRoute(
        path: AppRoutes.athleteTrainingMore,
        name: AppRouteNames.athleteTrainingMore,
        builder: (_, _) => const AthleteTrainingMorePage(),
      ),
      stub('/r/classes', AppRouteNames.athleteTrainingClasses),
      stub('/r/private', AppRouteNames.athletePrivateLessons),
      stub('/r/reviews', AppRouteNames.athleteTrainingReviews),
      stub('/r/professors', AppRouteNames.athleteTrainingProfessors),
      stub('/r/find', AppRouteNames.athleteTrainingFindProfessor),
      stub('/r/plans', AppRouteNames.athleteTrainingPlans),
      stub('/r/add', AppRouteNames.athleteTrainingAdd),
      stub('/r/agenda', AppRouteNames.athleteTrainingAgenda),
      stub(
        '/r/makeup',
        AppRouteNames.athleteTrainingMakeup,
        (s) => 'repor ${s.uri.queryParameters['credito']}',
      ),
      stub(
        '/r/billing',
        AppRouteNames.athleteBilling,
        (s) => 'cobrancas ${s.uri.queryParameters['tipo']}',
      ),
      stub('/r/class/:enrollmentId', AppRouteNames.athleteTrainingArenaClass),
      stub(
        '/r/review/:key',
        AppRouteNames.athleteTrainingReview,
        (s) =>
            '${s.pathParameters['key']} '
            'nota ${s.uri.queryParameters['n']}',
      ),
      stub(
        '/r/book/:professorUid',
        AppRouteNames.athletePrivateLessonBook,
        (s) => 'agendar ${s.pathParameters['professorUid']}',
      ),
      stub(
        '/r/chat/:conversationId',
        AppRouteNames.athleteConversation,
        (s) => 'conversa ${s.pathParameters['conversationId']}',
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        professorLinksClockProvider.overrideWithValue(() => _now),
        myClassAgendaProvider.overrideWith((ref) async => classes ?? _classes),
        athletePrivateLessonsProvider.overrideWith(
          (ref) => Stream.value(lessons ?? [_lesson]),
        ),
        myClassReviewsProvider.overrideWith((ref) => Stream.value(reviews)),
        myClassChargesProvider.overrideWith((ref) async => charges),
        myProfessorsProvider.overrideWith((ref) async => professors),
        athleteTrainingPlansProvider.overrideWith((ref) async => plans),
        athleteClassCreditsProvider.overrideWith((ref) async => credits),
        athleteTrainingCentersDataProvider.overrideWith(
          (ref) async => MyTrainingCentersData(centers: centers),
        ),
        messagesRepositoryProvider.overrideWithValue(
          messages ?? _FakeMessages(),
        ),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: light ? AppTheme.light : AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await _settle(tester);
  return router;
}

/// Vale a troca de arranjo inteira (420 ms).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _keys = ['classes', 'reviews', 'plans', 'professors', 'private', 'find'];

Finder _tile(String k) => find.byKey(Key('training-more-$k'));

Finder _shortcut(String id) => find.byKey(Key('training-shortcut-$id'));

Finder _in(String k, String text) =>
    find.descendant(of: _tile(k), matching: find.text(text));

final _allReviewed = [_review('21'), _review('22')];

//MAIN
void main() {
  setUpAll(() async {
    await initializeNexagoEventTimezone();
  });

  group('blocos', () {
    testWidgets('os seis destinos, cada um com o seu dado', (tester) async {
      await _pump(tester);
      for (final k in _keys) {
        expect(_tile(k), findsOneWidget, reason: k);
      }
      expect(_in('classes', 'SÁB 26/12'), findsOneWidget);
      expect(_in('classes', 'Amanhã'), findsOneWidget);
      expect(_in('classes', 'Arena Praia Sul'), findsOneWidget);
      expect(_in('classes', 'Presença em dezembro'), findsOneWidget);
      // Duas presenças e uma falta: a aula de amanhã ainda não conta.
      expect(find.text('2 de 3', findRichText: true), findsOneWidget);
      expect(_in('professors', 'Rafael'), findsOneWidget);
      expect(_in('professors', 'Marina'), findsOneWidget);
      expect(_in('private', 'SEG 28/12'), findsOneWidget);
      expect(_in('private', 'Confirmada'), findsOneWidget);
      // Sem busca de rede, o radar não promete quantos são.
      expect(_in('find', 'Perto\nde você'), findsOneWidget);
    });

    for (final (k, name) in const [
      ('classes', AppRouteNames.athleteTrainingClasses),
      ('private', AppRouteNames.athletePrivateLessons),
      ('reviews', AppRouteNames.athleteTrainingReviews),
      ('professors', AppRouteNames.athleteTrainingProfessors),
      ('find', AppRouteNames.athleteTrainingFindProfessor),
      ('plans', AppRouteNames.athleteTrainingPlans),
    ]) {
      testWidgets('tocar em $k abre o destino', (tester) async {
        await _pump(tester);
        await tester.tap(_tile(k));
        await _settle(tester);
        expect(find.text(name), findsOneWidget);
      });
    }
  });

  group('arranjo', () {
    testWidgets('com treino para avaliar, o bloco cheio vem logo depois', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.byType(TrainingMorePendingReviewTile), findsOneWidget);
      expect(_in('reviews', '2'), findsOneWidget);
      expect(
        tester.getTopLeft(_tile('reviews')).dy,
        lessThan(tester.getTopLeft(_tile('plans')).dy),
      );
      expect(find.text('Segure um bloco para ver atalhos'), findsOneWidget);
    });

    testWidgets('sem avaliar e com mensalidade: avaliações descem', (
      tester,
    ) async {
      await _pump(tester, reviews: _allReviewed);
      expect(find.byType(TrainingMorePendingReviewTile), findsNothing);
      expect(_in('reviews', 'Tudo avaliado'), findsOneWidget);
      expect(
        tester.getTopLeft(_tile('reviews')).dy,
        greaterThan(tester.getBottomLeft(_tile('private')).dy),
      );
      expect(find.text('Segure um bloco para ver atalhos'), findsOneWidget);
    });

    testWidgets('tudo em dia: particulares sobem e nada pende', (tester) async {
      await _pump(tester, reviews: _allReviewed, charges: const []);
      expect(find.text('Tudo em dia'), findsOneWidget);
      expect(_in('plans', 'Tudo pago'), findsOneWidget);
      expect(
        tester.getTopLeft(_tile('private')).dy,
        lessThan(tester.getTopLeft(_tile('professors')).dy),
      );
    });

    testWidgets('sem animação, troca de arranjo na hora', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester);
      expect(
        tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration,
        Duration.zero,
      );
    });
  });

  group('mensalidade', () {
    testWidgets('em aberto mostra o valor e o vencimento', (tester) async {
      await _pump(tester);
      expect(_in('plans', 'EM ABERTO'), findsOneWidget);
      expect(_in('plans', '280'), findsOneWidget);
      expect(
        find.descendant(
          of: _tile('plans'),
          matching: find.text('Vence 05/01', findRichText: true),
        ),
        findsOneWidget,
      );
    });

    testWidgets('fatura do centro também conta como em aberto', (tester) async {
      await _pump(
        tester,
        reviews: _allReviewed,
        charges: const [],
        centers: const [
          TrainingCenterLink(
            centerId: 'ct1',
            name: 'CT Areia Forte',
            invoices: [
              CenterInvoice(
                invoiceId: 'i1',
                reference: 'Dezembro',
                amountCents: 31050,
                dueDate: '2026-12-10',
                status: 'pending',
              ),
            ],
          ),
        ],
      );
      expect(_in('plans', 'VENCIDA'), findsOneWidget);
      expect(_in('plans', '310'), findsOneWidget);
      expect(_in('plans', ',50'), findsOneWidget);
      expect(find.text('Tudo em dia'), findsNothing);
    });
  });

  testWidgets('estrela abre a avaliação com a nota marcada', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('training-more-review-star-4')));
    await _settle(tester);
    expect(find.text('a_s22 nota 4'), findsOneWidget);
  });

  group('atalhos', () {
    testWidgets('segurar abre as ações; tocar fora fecha', (tester) async {
      await _pump(tester, credits: const [_credit]);
      await tester.longPress(_tile('classes'));
      await _settle(tester);
      expect(find.text('Ver aula de sáb 26/12'), findsOneWidget);
      expect(find.text('Confirmar presença'), findsOneWidget);
      expect(find.text('Avisar que não vou'), findsOneWidget);
      expect(find.text('Repor aula (1 crédito)'), findsOneWidget);
      expect(find.text('Agenda completa'), findsOneWidget);

      await tester.tapAt(const Offset(380, 1390));
      await _settle(tester);
      expect(find.byKey(const Key('training-shortcuts-menu')), findsNothing);
      expect(_tile('classes'), findsOneWidget);

      await tester.longPress(_tile('classes'));
      await _settle(tester);
      await tester.tap(_shortcut('class-makeup'));
      await _settle(tester);
      expect(find.text('repor cr1'), findsOneWidget);
    });

    testWidgets('professores: mensagem abre a conversa', (tester) async {
      final messages = _FakeMessages();
      await _pump(tester, messages: messages);
      await tester.longPress(_tile('professors'));
      await _settle(tester);
      expect(find.text('Agendar com Marina'), findsOneWidget);
      await tester.tap(_shortcut('message-rl'));
      await _settle(tester);
      expect(messages.opened, ['rl']);
      expect(find.text('conversa conv-rl'), findsOneWidget);
    });

    testWidgets('particulares: agendar e remarcar', (tester) async {
      await _pump(tester);
      await tester.longPress(_tile('private'));
      await _settle(tester);
      expect(find.text('Remarcar seg 28/12'), findsOneWidget);
      await tester.tap(_shortcut('book-mc'));
      await _settle(tester);
      expect(find.text('agendar mc'), findsOneWidget);
    });

    testWidgets('planos: pagar e cobranças', (tester) async {
      await _pump(tester);
      await tester.longPress(_tile('plans'));
      await _settle(tester);
      expect(find.text('Pagar mensalidade'), findsOneWidget);
      expect(find.text('Plano em Arena Praia Sul'), findsOneWidget);
      await tester.tap(_shortcut('plan-charges'));
      await _settle(tester);
      expect(find.textContaining('cobrancas'), findsOneWidget);
    });

    testWidgets('bloco com uma ação só não ganha menu', (tester) async {
      for (final k in ['find', 'reviews']) {
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, reviews: _allReviewed);
        await tester.longPress(_tile(k));
        await _settle(tester);
        expect(find.byKey(const Key('training-shortcuts-menu')), findsNothing);
      }
    });

    testWidgets('leitor de tela tem o dado, as ações e as estrelas', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      final node = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Aulas particulares')),
      );
      final data = node.getSemanticsData();
      expect(data.label, contains('seg 28/12 às 18:30, Marina Costa'));
      final labels = [
        for (final id in data.customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)!.label,
      ];
      expect(labels, containsAll(['Agendar com Marina', 'Remarcar seg 28/12']));
      expect(
        find.bySemanticsLabel(RegExp('Presença em dezembro: 2 de 3 aulas')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('^Minhas avaliações. 2 treinos')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Dar nota 5 de 5'), findsOneWidget);
      handle.dispose();
    });
  });

  testWidgets('sem nada ainda: cada bloco convida, sem zero nem "em dia"', (
    tester,
  ) async {
    await _pump(
      tester,
      classes: const [],
      lessons: const [],
      charges: const [],
      professors: const [],
      plans: const MyTrainingPlans(),
    );
    for (final k in _keys) {
      expect(_tile(k), findsOneWidget, reason: k);
    }
    expect(find.text('Nenhuma aula marcada'), findsOneWidget);
    expect(find.text('Nenhuma marcada'), findsOneWidget);
    expect(find.text('Nenhum ainda'), findsOneWidget);
    expect(find.text('Nenhum plano ativo'), findsOneWidget);
    expect(find.text('Avalie a aula depois do treino'), findsOneWidget);
    expect(find.textContaining('Presença em'), findsNothing);
    expect(find.text('Tudo em dia'), findsNothing);
    expect(find.text('Segure um bloco para ver atalhos'), findsNothing);

    await tester.tap(find.byKey(const Key('training-more-classes-add')));
    await _settle(tester);
    expect(find.text(AppRouteNames.athleteTrainingAdd), findsOneWidget);
  });

  for (final (width, scale) in [
    (320.0, 1.0),
    (320.0, 2.0),
    (360.0, 1.3),
    (390.0, 1.6),
    (1024.0, 1.0),
  ]) {
    testWidgets('não estoura em $width com texto $scale×', (tester) async {
      // Um overflow vira exceção e derruba o teste.
      for (final (reviews, charges, empty) in [
        (const <ClassReview>[], const [_charge, _charge], false),
        (_allReviewed, const [_charge], false),
        (_allReviewed, const <ClassChargeEntry>[], false),
        (const <ClassReview>[], const <ClassChargeEntry>[], true),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await _pump(
          tester,
          size: Size(width, 6000),
          textScale: scale,
          light: scale > 1,
          reviews: reviews,
          charges: charges,
          classes: empty ? const [] : null,
          lessons: empty ? const [] : null,
          professors: empty ? const [] : _professors,
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('atalhos cabem em $width com texto $scale×', (tester) async {
      await _pump(tester, size: Size(width, 700), textScale: scale);
      await tester.longPress(_tile('classes'));
      await _settle(tester);
      final menu = tester.getRect(
        find.byKey(const Key('training-shortcuts-menu')),
      );
      expect(menu.top, greaterThanOrEqualTo(0));
      expect(menu.bottom, lessThanOrEqualTo(700));
      expect(tester.takeException(), isNull);
    });
  }
}
