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
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_routes.dart';
import 'package:nexago_app/features/messages/application/messages_providers.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_availability_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_evaluations_providers.dart';
import 'package:nexago_app/features/professor_mode/application/professor_lesson_plans_providers.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_evaluations.dart';

import '../../class_directory/class_directory_test_support.dart';
import 'evolution_fixtures.dart';

const evolutionPhone = Size(390, 844);
const evolutionPhoneSafe = EdgeInsets.only(top: 47, bottom: 34);

/// Pasta das capturas: `EVOLUTION_SHOTS=/caminho flutter test <arquivo>`.
/// Sem a variável, os testes de captura são pulados.
final evolutionShotsDir = Platform.environment['EVOLUTION_SHOTS'];

Future<void> setUpEvolutionTests() async {
  await initializeNexagoEventTimezone();
  await loadClassDirectoryFonts();
}

Finder evolutionKey(String id) => find.byKey(Key('evolution-$id'));

/// Abre a aba Evolução dentro de Meus treinos, com a barra.
Future<GoRouter> pumpEvolution(
  WidgetTester tester, {
  List<ProfessorEvaluation>? evaluations,
  Stream<List<ProfessorEvaluation>> Function()? stream,
  Future<List<ClassAgendaEntry>>? history,
  Size size = evolutionPhone,
  EdgeInsets safeArea = evolutionPhoneSafe,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool still = true,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom)
    ..viewPadding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = GoRouter(
    initialLocation: AppRoutes.athleteTrainingEvolution,
    routes: athleteTrainingRoutes(),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        professorLinksClockProvider.overrideWithValue(() => evolutionNow),
        myClassAgendaProvider.overrideWith((ref) async => const []),
        athleteTrainingClassHistoryProvider.overrideWith(
          (ref) => history ?? Future.value(trainingHistory),
        ),
        athletePrivateLessonsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
        athleteLessonPlanViewsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
        receivedEvaluationsProvider.overrideWith(
          (ref) => stream?.call() ?? Stream.value(evaluations ?? sixMonths),
        ),
        myProfessorsProvider.overrideWith((ref) async => const []),
        myClassChargesProvider.overrideWith((ref) async => const []),
        unreadMessagesCountProvider.overrideWith((ref) => 0),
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
  await settleEvolution(tester);
  return router;
}

/// Sem `pumpAndSettle`: o giro de carregamento nunca para.
Future<void> settleEvolution(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> tapEvolution(WidgetTester tester, String id) async {
  await tester.tap(evolutionKey(id));
  await settleEvolution(tester);
}

/// Grava a tela inteira em `<EVOLUTION_SHOTS>/<name>.png`.
Future<void> saveEvolutionShot(WidgetTester tester, String name) async {
  final folder = evolutionShotsDir;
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
