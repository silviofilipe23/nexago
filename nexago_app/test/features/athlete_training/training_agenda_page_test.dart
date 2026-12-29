import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_agenda_page.dart';
import 'package:nexago_app/features/messages/application/messages_providers.dart';
import 'package:nexago_app/features/messages/domain/messages.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_availability_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_lesson_plans_providers.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';

// Qui 14/01/2027 15:48 em São Paulo.
final _now = DateTime.utc(2027, 1, 14, 18, 48);

/// Agenda do servidor em memória: "Vou"/"Não vou" mudam a aula de verdade.
class _FakePresence implements ClassPresenceRepository {
  _FakePresence(this.rsvp);

  final Map<String, String> rsvp;
  final calls = <String>[];

  /// Quantas vezes a agenda do servidor foi buscada.
  int fetches = 0;

  @override
  Future<ClassRsvpResult> respond({
    required String sessionId,
    required bool going,
    String? reason,
    String? message,
  }) async {
    rsvp[sessionId] = going ? 'going' : 'not_going';
    calls.add('$sessionId ${rsvp[sessionId]}');
    return const ClassRsvpResult(credit: 'late');
  }

  @override
  Future<List<ClassMakeupCredit>> fetchCredits() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

ClassAgendaEntry _turma(
  String date, {
  String? mark,
  String? rsvp,
  String status = 'scheduled',
  String start = '19:00',
  String end = '20:30',
}) => ClassAgendaEntry(
  sessionId: 't$date',
  arenaId: 'a1',
  arenaName: 'Arena Beira-Mar',
  classId: 'c1',
  className: 'Turma Intermediário B',
  teacherName: 'Thiago Alves',
  courtName: 'Quadra 3',
  date: date,
  startTime: start,
  endTime: end,
  startAt: null,
  status: status,
  role: 'student',
  kind: 'regular',
  myMark: mark,
  myRsvp: rsvp,
);

PrivateLesson _particular(int month, int day) => PrivateLesson(
  id: 'p$month-$day',
  professorUid: 'pm',
  professorName: 'Paula Menezes',
  athleteId: 'me',
  athleteName: 'Eu',
  startAt: DateTime.utc(2027, month, day, 10),
  endAt: DateTime.utc(2027, month, day, 11),
  durationMin: 60,
  status: PrivateLessonStatus.confirmed,
);

const _center = TrainingCenterLink(
  centerId: 'ct',
  name: 'CT Areia Forte',
  sessions: [
    CenterSession(
      sessionId: 'c30',
      classId: 'k',
      className: 'Físico na areia',
      date: '2026-12-30',
      startTime: '07:00',
      status: 'done',
      myMark: 'present',
    ),
    CenterSession(
      sessionId: 'c16',
      classId: 'k',
      className: 'Técnico de ataque',
      date: '2027-01-16',
      startTime: '09:00',
      durationMin: 90,
      coachName: 'Rafa Duarte',
      locationName: 'CT Areia Forte',
      courtName: 'Quadra 4',
      locationChanged: true,
    ),
  ],
);

class _Env {
  _Env(this.router, this.presence);
  final GoRouter router;
  final _FakePresence presence;
}

Future<_Env> _pump(
  WidgetTester tester, {
  bool center = true,
  bool privates = true,
  bool professor = true,
  bool plan = false,
  DateTime? now,
  ThemeData? theme,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final presence = _FakePresence({});
  Widget stub(String label) => Scaffold(body: Text(label));
  final router = GoRouter(
    initialLocation: AppRoutes.athleteTrainingAgenda,
    routes: [
      GoRoute(path: AppRoutes.athleteTrainings, builder: (_, _) => stub('hub')),
      GoRoute(
        path: AppRoutes.athleteTrainingAgenda,
        builder: (_, _) => const AthleteTrainingAgendaPage(),
      ),
      GoRoute(
        path: AppRoutes.athletePrivateLessons,
        name: AppRouteNames.athletePrivateLessons,
        builder: (_, _) => stub('particulares'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        professorLinksClockProvider.overrideWithValue(() => now ?? _now),
        classPresenceRepositoryProvider.overrideWithValue(presence),
        myClassAgendaProvider.overrideWith((ref) async {
          presence.fetches++;
          return [
            _turma('2027-01-07', mark: 'absent', status: 'completed'),
            _turma('2027-01-12', mark: 'excused', status: 'completed'),
            _turma('2027-01-14', rsvp: presence.rsvp['t2027-01-14']),
            _turma('2027-01-19'),
            _turma('2027-01-21', status: 'canceled'),
            _turma('2027-02-02'),
          ];
        }),
        athletePrivateLessonsProvider.overrideWith(
          (ref) => Stream.value([
            if (privates) ...[_particular(1, 14), _particular(1, 18)],
          ]),
        ),
        athleteTrainingCentersDataProvider.overrideWith(
          (ref) async => MyTrainingCentersData(centers: [if (center) _center]),
        ),
        athleteLessonPlanViewsProvider.overrideWith(
          (ref) => Stream.value([
            if (plan)
              const LessonPlanView(
                id: 'v1',
                planId: 'a1_session_t2027-01-14',
                kind: LessonPlanKind.session,
                professorName: 'Thiago Alves',
                lessonTitle: 'Turma Intermediário B',
                date: '2027-01-14',
              ),
          ]),
        ),
        myProfessorsProvider.overrideWith(
          (ref) async => [
            if (professor)
              const MyProfessor(professorUid: 'pm', name: 'Paula Menezes'),
          ],
        ),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Env(router, presence);
}

Finder _key(String k) => find.byKey(Key(k));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(_key(key)).data!;

String _label(WidgetTester tester, String key) =>
    tester.getSemantics(_key(key)).label;

void main() {
  setUpAll(initializeNexagoEventTimezone);

  testWidgets('abre no mês de hoje com hoje escolhido', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(_text(tester, 'training-agenda-title'), 'Janeiro');
    expect(_text(tester, 'training-agenda-day-title'), 'Hoje, quinta 14');
    expect(_text(tester, 'training-agenda-day-caption'), '2 TREINOS');
    expect(_key('training-agenda-today'), findsNothing);
    for (final m in ['2026-12', '2027-01', '2027-02']) {
      expect(_key('training-agenda-month-$m'), findsOneWidget);
    }
    expect(
      _label(tester, 'training-agenda-day-2027-01-14'),
      'quinta 14, hoje, 2 treinos, 1 feito, 1 pela frente',
    );
    // A particular já feita fica compacta, sem expandir.
    expect(_key('training-agenda-row-p1-14'), findsOneWidget);
    expect(_key('training-agenda-toggle-p1-14'), findsNothing);
    // Outro mês não tem alvo.
    expect(_key('training-agenda-day-2026-12-31'), findsNothing);
    semantics.dispose();
  });

  testWidgets('tocar num dia troca a folha; "Hoje" volta', (tester) async {
    await _pump(tester);
    await _tap(tester, 'training-agenda-day-2027-01-16');
    expect(_text(tester, 'training-agenda-day-title'), 'Sábado 16');
    expect(
      _text(tester, 'training-agenda-day-caption'),
      '1 TREINO · EM 2 DIAS',
    );
    expect(_key('training-agenda-row-c16'), findsOneWidget);
    expect(find.text('LOCAL DIFERENTE NESTA AULA'), findsOneWidget);
    expect(_key('training-agenda-hero'), findsNothing);

    await _tap(tester, 'training-agenda-today');
    expect(_text(tester, 'training-agenda-day-title'), 'Hoje, quinta 14');
  });

  testWidgets('deslizar a folha vai para o dia vizinho', (tester) async {
    await _pump(tester);
    await tester.drag(_key('training-agenda-day-title'), const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(_text(tester, 'training-agenda-day-title'), 'Amanhã, sexta 15');
    // Deslize curto volta ao lugar.
    await tester.drag(_key('training-agenda-day-title'), const Offset(-40, 0));
    await tester.pumpAndSettle();
    expect(_text(tester, 'training-agenda-day-title'), 'Amanhã, sexta 15');
  });

  testWidgets('trocar de mês pelo rótulo e pelo deslize', (tester) async {
    await _pump(tester);
    await _tap(tester, 'training-agenda-month-2026-12');
    expect(_text(tester, 'training-agenda-title'), 'Dezembro');
    // Mês passado abre no último treino.
    expect(_text(tester, 'training-agenda-day-title'), 'Quarta 30');

    // Não há mês antes: o gesto resiste.
    await tester.drag(_key('training-agenda-grid'), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(_text(tester, 'training-agenda-title'), 'Dezembro');

    await tester.drag(_key('training-agenda-grid'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(_text(tester, 'training-agenda-day-title'), 'Hoje, quinta 14');
    await tester.drag(_key('training-agenda-grid'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    // Mês futuro abre no primeiro treino.
    expect(_text(tester, 'training-agenda-title'), 'Fevereiro');
    expect(_text(tester, 'training-agenda-day-title'), 'Terça 2');
    // Fora da janela (até 18/02) não tem toque.
    expect(_key('training-agenda-day-2027-02-18'), findsOneWidget);
    expect(_key('training-agenda-day-2027-02-19'), findsNothing);
  });

  testWidgets('Mês ⇄ Semana recolhe a grade e atravessa a virada', (
    tester,
  ) async {
    await _pump(tester);
    final full = tester.getSize(_key('training-agenda-grid')).height;
    await _tap(tester, 'training-agenda-mode-week');
    expect(tester.getSize(_key('training-agenda-grid')).height, full - 4 * 48);
    expect(_text(tester, 'training-agenda-week-label'), 'SEMANA 11 A 17');
    expect(
      _key('training-agenda-day-2027-01-11').hitTestable(),
      findsOneWidget,
    );
    expect(_key('training-agenda-day-2027-01-04').hitTestable(), findsNothing);

    for (var i = 0; i < 2; i++) {
      await tester.drag(_key('training-agenda-grid'), const Offset(200, 0));
      await tester.pumpAndSettle();
    }
    expect(_text(tester, 'training-agenda-week-label'), '28 DEZ A 3 JAN');
    expect(_text(tester, 'training-agenda-day-title'), 'Quinta 31');
    // Dia do outro mês responde no modo Semana.
    await _tap(tester, 'training-agenda-day-2027-01-02');
    expect(_text(tester, 'training-agenda-title'), 'Janeiro');

    // O puxador abre o mês de novo; puxar para cima recolhe.
    await _tap(tester, 'training-agenda-handle');
    expect(tester.getSize(_key('training-agenda-grid')).height, full);
    await tester.drag(_key('training-agenda-handle'), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(_key('training-agenda-week-label'), findsOneWidget);
  });

  testWidgets('resumo bate com as marcas do período', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    // 14 particular · 7 falta · 12 avisada · 14, 16, 18, 19 (21 cancelada).
    expect(
      _label(tester, 'training-agenda-summary'),
      'Resumo do mês: 1 feito, 1 falta, 1 avisada, 4 pela frente',
    );
    await _tap(tester, 'training-agenda-mode-week');
    expect(
      _label(tester, 'training-agenda-summary'),
      'Resumo da semana: 1 feito, 1 avisada, 2 pela frente',
    );
    semantics.dispose();
  });

  testWidgets('filtro por origem age na grade, no resumo e na folha', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    await _tap(tester, 'training-origin-center');
    expect(
      _label(tester, 'training-agenda-day-2027-01-14'),
      'quinta 14, hoje, livre',
    );
    expect(
      _label(tester, 'training-agenda-summary'),
      'Resumo do mês: 1 pela frente',
    );
    expect(find.text('Sem treino'), findsOneWidget);
    expect(
      find.text('Nenhum do centro. Há 2 de outras origens.'),
      findsOneWidget,
    );
    expect(find.text('Próximo: sábado 09:00'), findsOneWidget);

    await _tap(tester, 'training-agenda-show-all');
    expect(_key('training-agenda-hero'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('uma origem só: sem filtro', (tester) async {
    await _pump(tester, center: false, privates: false);
    expect(_key('training-origin-all'), findsNothing);
  });

  group('próximo treino', () {
    testWidgets('Vou confirma e a barra mostra a resposta', (tester) async {
      final env = await _pump(tester, plan: true);
      expect(_key('training-agenda-hero'), findsOneWidget);
      expect(find.text('em 3 h 12'), findsOneWidget);
      expect(
        find.text('Thiago Alves · Arena Beira-Mar · Quadra 3'),
        findsOneWidget,
      );
      expect(_key('training-next-plan'), findsOneWidget);

      await _tap(tester, 'training-presence-confirm');
      expect(env.presence.calls, ['t2027-01-14 going']);
      expect(find.text('Você vai'), findsOneWidget);
      expect(_key('training-presence-confirm'), findsNothing);
    });

    testWidgets('Não vou abre a folha do motivo; depois dá para voltar', (
      tester,
    ) async {
      final env = await _pump(tester);
      expect(_key('training-next-plan'), findsNothing);
      await _tap(tester, 'training-presence-not-going');
      expect(_key('training-not-going-sheet'), findsOneWidget);
      await _tap(tester, 'training-not-going-notify');
      expect(env.presence.calls, ['t2027-01-14 not_going']);
      await _tap(tester, 'training-not-going-done');
      expect(_key('training-not-going-sheet'), findsNothing);
      expect(find.text('Falta avisada'), findsOneWidget);
      await _tap(tester, 'training-presence-confirm');
      expect(find.text('Você vai'), findsOneWidget);
    });

    testWidgets('na janela da aula: check-in', (tester) async {
      await _pump(tester, now: DateTime.utc(2027, 1, 14, 21, 30));
      expect(_key('training-presence-checkin'), findsOneWidget);
      expect(find.text('em 30 min'), findsOneWidget);
    });

    testWidgets('quando é outro dia, o destaque fica no dia dele', (
      tester,
    ) async {
      // 22h de quinta: o próximo é sábado, no centro.
      await _pump(tester, now: DateTime.utc(2027, 1, 15, 1));
      expect(_key('training-agenda-hero'), findsNothing);
      await _tap(tester, 'training-agenda-next-training');
      expect(_text(tester, 'training-agenda-day-title'), 'Sábado 16');
      expect(_key('training-agenda-hero'), findsOneWidget);
      expect(find.text('em 2 dias'), findsOneWidget);
    });
  });

  testWidgets('card expande no lugar e responde a presença', (tester) async {
    final env = await _pump(tester);
    await _tap(tester, 'training-agenda-day-2027-01-19');
    expect(find.text('Horário'), findsNothing);
    await _tap(tester, 'training-agenda-toggle-t2027-01-19');
    expect(find.text('19:00 às 20:30'), findsOneWidget);
    expect(_key('training-agenda-open-t2027-01-19'), findsOneWidget);
    await _tap(tester, 'training-row-going-t2027-01-19');
    expect(env.presence.calls, ['t2027-01-19 going']);
    await _tap(tester, 'training-agenda-toggle-t2027-01-19');
    expect(find.text('Horário'), findsNothing);
  });

  group('dia livre', () {
    testWidgets('agendar particular e o próximo treino', (tester) async {
      final env = await _pump(tester);
      await _tap(tester, 'training-agenda-day-2027-01-15');
      expect(find.text('Dia livre'), findsOneWidget);
      expect(find.text('Próximo: sábado 09:00'), findsOneWidget);
      await _tap(tester, 'training-agenda-book');
      expect(
        env.router.routerDelegate.currentConfiguration.last.matchedLocation,
        AppRoutes.athletePrivateLessons,
      );
    });

    testWidgets('sem professor, ou no passado, não oferece agendar', (
      tester,
    ) async {
      await _pump(tester, professor: false);
      await _tap(tester, 'training-agenda-day-2027-01-15');
      expect(_key('training-agenda-empty'), findsOneWidget);
      expect(_key('training-agenda-book'), findsNothing);
      await _tap(tester, 'training-agenda-day-2027-01-08');
      expect(find.text('Nenhum treino neste dia.'), findsOneWidget);
    });

    testWidgets('longe demais para o centro: não promete dia livre', (
      tester,
    ) async {
      await _pump(tester);
      await _tap(tester, 'training-agenda-month-2027-02');
      await _tap(tester, 'training-agenda-day-2027-02-10');
      expect(find.text('Dia livre'), findsNothing);
      expect(find.textContaining('3 semanas de antecedência'), findsOneWidget);
    });
  });

  testWidgets('puxar para baixo busca a agenda de novo', (tester) async {
    final env = await _pump(tester);
    expect(env.presence.fetches, 1);
    await tester.fling(
      _key('training-agenda-scroll'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(env.presence.fetches, 2);
  });

  testWidgets('voltar leva à aba Treinos', (tester) async {
    await _pump(tester);
    await _tap(tester, 'training-agenda-back');
    expect(find.text('hub'), findsOneWidget);
  });

  testWidgets('alvos de toque de 44 ou mais', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, plan: true);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('cabe em tela pequena, letra grande, tablet e tema claro', (
    tester,
  ) async {
    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(360, 740), 1.6),
      (Size(1024, 1366), 1.0),
    ]) {
      await _pump(tester, size: size, textScale: scale, theme: AppTheme.light);
      await _tap(tester, 'training-agenda-day-2027-01-16');
      await _tap(tester, 'training-agenda-toggle-c16');
      // Em tela baixa a grade saiu por cima com a rolagem.
      await tester.fling(
        _key('training-agenda-scroll'),
        const Offset(0, 500),
        2000,
      );
      await tester.pumpAndSettle();
      await _tap(tester, 'training-agenda-day-2027-01-15');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
