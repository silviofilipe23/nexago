import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/class_session_detail_page.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/class_review.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_lesson_plans_providers.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';

import 'class_ticket_fixtures.dart';

/// Pasta das capturas: `CLASS_TICKET_SHOTS=/caminho flutter test <arquivo>`.
/// Sem a variável, os testes de captura são pulados.
final classTicketShotsDir = Platform.environment['CLASS_TICKET_SHOTS'];

/// Fontes reais (a de teste é mais larga e acusa estouro que não existe no
/// aparelho) e datas em português. Chamar no `setUpAll`.
Future<void> setUpClassTicketTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), mono.load(), icons.load()]);
}

/// O servidor de mentira: responde à presença e muda a agenda e os créditos.
class FakeClassTicketServer extends Fake implements ClassPresenceRepository {
  FakeClassTicketServer(this.entry, {this.credits = const []});

  /// `null` = a aula não está mais na agenda.
  ClassAgendaEntry? entry;
  List<ClassMakeupCredit> credits;
  final calls = <String>[];

  /// Com ela, `respond` falha.
  ClassPresenceException? failure;
  bool agendaFails = false;

  Future<List<ClassAgendaEntry>> agenda() async {
    final current = entry;
    return agendaFails || current == null ? const [] : [current];
  }

  @override
  Future<ClassRsvpResult> respond({
    required String sessionId,
    required bool going,
    String? reason,
    String? message,
  }) async {
    calls.add('$sessionId ${going ? 'going' : 'not_going'}');
    final error = failure;
    if (error != null) throw error;
    entry = ticketEntry(
      rsvp: going ? 'going' : 'not_going',
      mark: going ? null : 'excused',
    );
    credits = going ? const [] : const [ticketCredit];
    return ClassRsvpResult(
      credit: going ? null : 'granted',
      creditId: going ? null : 'cr1',
    );
  }

  @override
  Future<List<ClassMakeupCredit>> fetchCredits() async => credits;
}

/// O celular do desenho.
const ticketPhone = Size(390, 844);
const ticketPhoneSafe = EdgeInsets.only(top: 59, bottom: 34);

/// Treinos anteriores que dão os números do desenho: 7º do mês, 5 semanas.
List<ClassAgendaEntry> _history() => [
  for (final date in [
    '2026-12-02',
    '2026-12-07',
    '2026-12-09',
    '2026-12-14',
    '2026-12-16',
    '2026-12-21',
    '2026-11-30',
  ])
    ticketEntry(
      sessionId: 's-$date',
      date: date,
      mark: 'present',
      status: 'completed',
    ),
];

/// Abre a tela pela mesma porta da Agenda, com as rotas para onde ela leva.
Future<void> pumpClassTicket(
  WidgetTester tester, {
  required ClassAgendaEntry entry,
  required DateTime now,
  FakeClassTicketServer? server,
  LessonPlanView? plan,
  List<ClassReview> reviews = const [],
  Size size = ticketPhone,
  EdgeInsets safeArea = ticketPhoneSafe,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool still = true,
  AthleteProfile? athlete,
  DateTime Function()? clock,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final backend = server ?? FakeClassTicketServer(entry);
  final router = _router(entry);
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        professorLinksClockProvider.overrideWithValue(clock ?? () => now),
        classPresenceRepositoryProvider.overrideWithValue(backend),
        myClassAgendaProvider.overrideWith((ref) => backend.agenda()),
        classStoryHistoryProvider.overrideWith((ref, _) async => _history()),
        athleteLessonPlanViewsProvider.overrideWith(
          (ref) => Stream.value([?plan]),
        ),
        myClassReviewsProvider.overrideWith((ref) => Stream.value(reviews)),
        athleteProfileProvider.overrideWith((ref) => Stream.value(athlete)),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: AppTextScale(child: child!),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await settleTicket(tester);
}

GoRouter _router(ClassAgendaEntry entry) {
  Widget stub(String text) => Scaffold(body: Text(text));
  return GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () => openClassSessionDetail(context, entry),
            child: const Text('abrir'),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.athleteTrainingCheckIn,
        name: AppRouteNames.athleteTrainingCheckIn,
        builder: (_, s) => stub('check-in ${s.pathParameters['sessionId']}'),
      ),
      GoRoute(
        path: AppRoutes.athleteTrainingMakeup,
        name: AppRouteNames.athleteTrainingMakeup,
        builder: (_, s) =>
            stub('reposição ${s.uri.queryParameters['credito']}'),
      ),
      GoRoute(
        path: AppRoutes.athleteTrainingReview,
        name: AppRouteNames.athleteTrainingReview,
        builder: (_, s) => stub(
          'avaliar ${s.pathParameters['key']} ${s.uri.queryParameters['n']}',
        ),
      ),
      GoRoute(
        path: AppRoutes.athleteLessonPlan,
        name: AppRouteNames.athleteLessonPlan,
        builder: (_, s) => stub('plano ${s.pathParameters['viewId']}'),
      ),
    ],
  );
}

/// Deixa a rota, os dados e as animações curtas do bilhete assentarem.
Future<void> settleTicket(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// Grava a tela inteira em `<CLASS_TICKET_SHOTS>/<name>.png`.
Future<void> saveClassTicketShot(WidgetTester tester, String name) async {
  // Sem isto as fotos saem em branco: no teste elas não decodificam sós.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await settleTicket(tester);
  final layer = tester.binding.rootElement!.renderObject!.debugLayer;
  final view = tester.binding.renderViews.first;
  await tester.runAsync(() async {
    final image = await (layer! as OffsetLayer).toImage(
      Offset.zero & view.size,
      pixelRatio: 2,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(classTicketShotsDir!).create(recursive: true);
    await File(
      '$classTicketShotsDir/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
