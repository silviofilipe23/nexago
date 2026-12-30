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
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_makeup_page.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';

import '../../athlete/class_ticket/class_ticket_fixtures.dart';
import '../../athlete/class_ticket/class_ticket_test_support.dart';
import 'makeup_fixtures.dart';

/// Pasta das capturas: `MAKEUP_SHOTS=/caminho flutter test <arquivo>`.
/// Sem a variável, os testes de captura são pulados.
final makeupShotsDir = Platform.environment['MAKEUP_SHOTS'];

/// O servidor de mentira: gasta o crédito ao marcar.
class FakeMakeupServer extends Fake implements ClassPresenceRepository {
  FakeMakeupServer({
    this.credits = const [makeupCredit],
    List<ClassMakeupOption>? options,
  }) : options = options ?? makeupOptions;

  List<ClassMakeupCredit> credits;
  List<ClassMakeupOption> options;
  final calls = <String>[];

  /// A falha de marcar ou de entrar na fila.
  Exception? failure;
  Exception? creditsFailure;
  Exception? optionsFailure;

  /// Com ela, a resposta espera.
  Completer<void>? gate;

  @override
  Future<List<ClassMakeupCredit>> fetchCredits() async {
    final error = creditsFailure;
    if (error != null) throw error;
    return credits;
  }

  @override
  Future<List<ClassMakeupOption>> fetchMakeupOptions(String creditId) async {
    final error = optionsFailure;
    if (error != null) throw error;
    final until = credits.firstWhere((c) => c.creditId == creditId).expiresOn;
    return [
      for (final o in options)
        if (o.date.compareTo(until) <= 0) o,
    ];
  }

  @override
  Future<void> bookMakeup({
    required String creditId,
    required String sessionId,
  }) async {
    await _answer('book $creditId $sessionId');
    credits = [
      for (final c in credits)
        if (c.creditId != creditId) c,
    ];
  }

  @override
  Future<bool> joinWaitlist({
    required String creditId,
    required String classId,
  }) async {
    await _answer('waitlist $creditId $classId');
    return false;
  }

  Future<void> _answer(String call) async {
    calls.add(call);
    await gate?.future;
    final error = failure;
    if (error != null) throw error;
  }
}

Finder makeupKey(String id) => find.byKey(Key('training-makeup-$id'));

/// Abre a tela a partir de Minhas aulas ([isFromClasses]) ou de outra.
Future<FakeMakeupServer> pumpMakeup(
  WidgetTester tester, {
  FakeMakeupServer? server,
  String? creditId,
  bool isFromClasses = true,
  Size size = ticketPhone,
  EdgeInsets safeArea = ticketPhoneSafe,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool still = true,
  bool isOverDetail = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final backend = server ?? FakeMakeupServer();
  final router = _router(isFromClasses: isFromClasses);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        professorLinksClockProvider.overrideWithValue(() => ticketBefore),
        classPresenceRepositoryProvider.overrideWithValue(backend),
        myClassAgendaProvider.overrideWith((ref) async => const []),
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
  if (isOverDetail) {
    // Como o app abre o detalhe da aula: por cima, fora do roteador.
    unawaited(
      Navigator.of(tester.element(find.text('minhas aulas'))).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('bilhete da aula')),
        ),
      ),
    );
    await settleTicket(tester);
  }
  unawaited(
    router.pushNamed(
      AppRouteNames.athleteTrainingMakeup,
      queryParameters: {'credito': ?creditId},
    ),
  );
  await settleTicket(tester);
  return backend;
}

GoRouter _router({required bool isFromClasses}) {
  Widget stub(String text) => Scaffold(body: Text(text));
  return GoRouter(
    initialLocation: isFromClasses ? AppRoutes.athleteTrainingClasses : '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => stub('detalhe da aula')),
      GoRoute(
        path: AppRoutes.athleteTrainingClasses,
        name: AppRouteNames.athleteTrainingClasses,
        builder: (_, _) => stub('minhas aulas'),
      ),
      GoRoute(
        path: AppRoutes.athleteTrainingMakeup,
        name: AppRouteNames.athleteTrainingMakeup,
        builder: (_, s) => AthleteTrainingMakeupPage(
          creditId: s.uri.queryParameters['credito'],
        ),
      ),
    ],
  );
}

Future<void> tapMakeup(WidgetTester tester, String id) async {
  await tester.ensureVisible(makeupKey(id));
  await tester.pump();
  await tester.tap(makeupKey(id));
  await settleTicket(tester);
}

/// Grava a tela inteira em `<MAKEUP_SHOTS>/<name>.png`.
Future<void> saveMakeupShot(WidgetTester tester, String name) async {
  final folder = makeupShotsDir;
  if (folder == null) return;
  final layer = tester.binding.rootElement?.renderObject?.debugLayer;
  final view = tester.binding.renderViews.first;
  await tester.runAsync(() async {
    final image = await (layer as OffsetLayer).toImage(
      Offset.zero & view.size,
      pixelRatio: 2,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    if (bytes != null) {
      await File('$folder/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    }
    image.dispose();
  });
}
