import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_classes_page.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_availability_providers.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';

import 'wallet_fixtures.dart';

/// Pasta das capturas: `WALLET_SHOTS=/caminho flutter test <arquivo>`. Sem a
/// variável, os testes de captura são pulados.
final walletShotsDir = Platform.environment['WALLET_SHOTS'];

const walletPhone = Size(390, 844);
const walletPhoneSafe = EdgeInsets.only(top: 59, bottom: 34);

/// O servidor de mentira: responde e muda a agenda.
class FakeWalletServer extends Fake implements ClassPresenceRepository {
  FakeWalletServer({
    List<ClassAgendaEntry>? classes,
    List<ClassAgendaEntry>? history,
    this.privates = const [],
    this.centers = const [],
    this.credits = const [],
  }) : classes = classes ?? const [],
       history = history ?? const [];

  /// O exemplo inteiro do desenho.
  factory FakeWalletServer.full() => FakeWalletServer(
    classes: walletUpcomingClasses(),
    history: walletHistory(),
    privates: walletPrivates(),
    centers: [walletCenter()],
    credits: const [walletCredit],
  );

  List<ClassAgendaEntry> classes;
  final List<ClassAgendaEntry> history;
  final List<PrivateLesson> privates;
  final List<TrainingCenterLink> centers;
  List<ClassMakeupCredit> credits;
  final calls = <String>[];

  /// As aulas cuja resposta espera este sinal.
  final waiting = <String, Completer<void>>{};

  /// A releitura da agenda falha (o provider devolve a mesma lista).
  bool agendaFails = false;
  late List<ClassAgendaEntry> _served;
  List<ClassAgendaEntry> serveAgenda() =>
      agendaFails ? _served : _served = classes;

  /// As aulas cuja resposta falha.
  final failing = <String>{};

  @override
  Future<ClassRsvpResult> respond({
    required String sessionId,
    required bool going,
    String? reason,
    String? message,
  }) async {
    calls.add('$sessionId ${going ? 'going' : 'not_going'}');
    await waiting[sessionId]?.future;
    if (failing.contains(sessionId)) {
      throw const ClassPresenceException('Esta aula já começou.');
    }
    classes = [
      for (final c in classes)
        if (c.sessionId == sessionId && going) c.asGoing() else c,
    ];
    return const ClassRsvpResult(credit: null, creditId: null);
  }

  @override
  Future<List<ClassMakeupCredit>> fetchCredits() async => credits;
}

Future<GoRouter> pumpWallet(
  WidgetTester tester, {
  required FakeWalletServer server,
  DateTime Function()? clock,
  Size size = walletPhone,
  EdgeInsets safeArea = walletPhoneSafe,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool still = true,
  bool isLoading = false,
  bool historyFails = false,
  bool isSpoken = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = _router();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        professorLinksClockProvider.overrideWithValue(clock ?? () => walletNow),
        classPresenceRepositoryProvider.overrideWithValue(server),
        myClassAgendaProvider.overrideWith((ref) async => server.serveAgenda()),
        athleteTrainingClassHistoryProvider.overrideWith(
          (ref) async =>
              historyFails ? throw Exception('sem rede') : server.history,
        ),
        athletePrivateLessonsProvider.overrideWith(
          (ref) =>
              isLoading ? const Stream.empty() : Stream.value(server.privates),
        ),
        athleteTrainingCentersProvider.overrideWith(
          (ref) async => server.centers,
        ),
        athleteCenterTrialsProvider.overrideWith((ref) async => const []),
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
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: still, accessibleNavigation: isSpoken),
          child: AppTextScale(child: child!),
        ),
      ),
    ),
  );
  await settleWallet(tester);
  return router;
}

GoRouter _router() {
  Widget stub(String text) => Scaffold(body: Text(text));
  return GoRouter(
    initialLocation: AppRoutes.athleteTrainingClasses,
    routes: [
      GoRoute(
        path: AppRoutes.athleteTrainings,
        builder: (_, _) => stub('treinos'),
      ),
      GoRoute(
        path: AppRoutes.athleteTrainingClasses,
        builder: (_, _) => const AthleteTrainingClassesPage(),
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
        path: AppRoutes.athletePrivateLessons,
        name: AppRouteNames.athletePrivateLessons,
        builder: (_, _) => stub('particulares'),
      ),
    ],
  );
}

Future<void> settleWallet(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Finder walletKey(String key) => find.byKey(Key(key));

Future<void> tapWallet(WidgetTester tester, String key) async {
  await tester.tap(walletKey(key));
  await settleWallet(tester);
}

/// Grava a tela inteira em `<WALLET_SHOTS>/<name>.png`.
Future<void> saveWalletShot(WidgetTester tester, String name) async {
  // Sem isto as fotos saem em branco: no teste elas não decodificam sós.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await settleWallet(tester);
  final layer = tester.binding.rootElement!.renderObject!.debugLayer;
  final view = tester.binding.renderViews.first;
  await tester.runAsync(() async {
    final image = await (layer! as OffsetLayer).toImage(
      Offset.zero & view.size,
      pixelRatio: 2,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(walletShotsDir!).create(recursive: true);
    await File(
      '$walletShotsDir/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
