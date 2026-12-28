import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/class_directory/application/class_directory_providers.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory_logic.dart';
import 'package:nexago_app/features/class_directory/presentation/class_directory_page.dart';

/// As fontes reais: a de teste é bem mais larga e acusaria quebra e estouro que
/// não existem no aparelho. Chamar no `setUpAll`.
Future<void> loadClassDirectoryFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in [
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
  ]) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), mono.load(), icons.load()]);
}

DirectorySlot _slot(String level, int weekday, String time, int spots) =>
    DirectorySlot(
      className: directoryLevelLabel(level),
      level: level,
      weekdays: [weekday],
      startTime: time,
      openSpots: spots,
    );

ClassProvider _place(
  String id,
  String name, {
  ClassProviderKind kind = ClassProviderKind.arena,
  double? km,
  required List<String> sports,
  required List<String> people,
  required double price,
  double? trial,
  required int highlight,
  required List<DirectorySlot> schedule,
}) =>
    ClassProvider(
      kind: kind,
      id: id,
      name: name,
      city: 'Porto Alegre',
      sports: sports,
      classCount: schedule.length,
      openSpots: schedule.fold(0, (sum, s) => sum + s.openSpots),
      distanceKm: km,
      priceFromReais: price,
      professorCount: people.length,
      professors: [for (final p in people) DirectoryPerson(name: p)],
      highlight: schedule[highlight],
      schedule: schedule,
      trial: trial == null ? null : DirectoryTrial(priceReais: trial),
    );

const _vp = 'Vôlei de praia';
const _bt = 'Beach tennis';
const _fv = 'Futevôlei';
const _mid = 'intermediario';

/// Os sete resultados do desenho aprovado.
final List<ClassProvider> classDirectorySample = [
  _place(
    'cfc',
    'Arena CFC',
    km: 1.2,
    sports: const [_vp, _fv],
    people: const ['Bruno Lima', 'Carla Souza', 'Rafael Dias'],
    price: 180,
    trial: 0,
    highlight: 1,
    schedule: [
      _slot('iniciante', 2, '18:00', 5),
      _slot(_mid, 1, '19:00', 3),
      _slot(_mid, 3, '19:00', 0),
      _slot('avancado', 4, '20:00', 1),
      _slot('iniciante', 6, '09:00', 0),
      _slot('kids', 6, '10:00', 0),
    ],
  ),
  const ClassProvider(
    kind: ClassProviderKind.professor,
    id: 'duda',
    name: 'Duda Ferraz',
    sports: [_bt],
    distanceKm: 2.4,
    priceFromReais: 90,
    places: ['Arena Sul Beach', 'Arena CFC'],
    rating: 4.9,
    ratingCount: 38,
    acceptsPrivate: true,
  ),
  _place(
    'sul',
    'Arena Sul Beach',
    km: 3.1,
    sports: const [_bt, _vp],
    people: const ['Luiza Prado', 'Tiago Nunes'],
    price: 160,
    highlight: 1,
    schedule: [
      _slot('iniciante', 1, '18:00', 0),
      _slot(_mid, 3, '20:00', 0),
      _slot(_mid, 5, '19:00', 0),
      _slot('avancado', 2, '20:00', 0),
      _slot('iniciante', 6, '08:00', 0),
    ],
  ),
  const ClassProvider(
    kind: ClassProviderKind.professor,
    id: 'marcao',
    name: 'Marcão Vieira',
    sports: [_fv, _vp],
    distanceKm: 4,
    priceFromReais: 110,
    places: ['Arena Praia Norte'],
    rating: 4.7,
    ratingCount: 21,
  ),
  _place(
    'norte',
    'Arena Praia Norte',
    km: 5.6,
    sports: const [_fv],
    people: const ['Marcão Vieira'],
    price: 140,
    trial: 0,
    highlight: 0,
    schedule: [
      _slot('iniciante', 6, '09:00', 6),
      _slot(_mid, 4, '19:30', 2),
    ],
  ),
  _place(
    'elevacao',
    'CT Elevação Beach',
    kind: ClassProviderKind.center,
    sports: const [_vp],
    people: const ['Nina Alves', 'Gustavo Reis'],
    price: 240,
    trial: 30,
    highlight: 0,
    schedule: [
      _slot(_mid, 2, '07:00', 2),
      _slot(_mid, 4, '07:00', 2),
      _slot('avancado', 1, '06:30', 0),
      _slot('avancado', 3, '06:30', 1),
    ],
  ),
  _place(
    'saque',
    'CT Saque Forte',
    kind: ClassProviderKind.center,
    sports: const [_vp, _bt],
    people: const ['Igor Melo', 'Bia Costa', 'Leo Faria'],
    price: 210,
    highlight: 1,
    schedule: [
      _slot('iniciante', 1, '18:30', 4),
      _slot(_mid, 4, '18:30', 1),
      _slot(_mid, 6, '10:00', 3),
      _slot('avancado', 2, '19:30', 0),
      _slot('avancado', 5, '18:30', 2),
    ],
  ),
];

/// Monta a página com a escala de texto do app, como no aparelho. [load]
/// troca a resposta da busca.
Future<ProviderContainer> pumpClassDirectory(
  WidgetTester tester, {
  Future<List<ClassProvider>> Function()? load,
  Brightness brightness = Brightness.dark,
  Size size = const Size(390, 844),
  EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
  double textScale = 1,
  bool disableAnimations = false,
  bool hasLevel = true,
  bool hasLocation = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final insets = FakeViewPadding(
    left: safeArea.left,
    top: safeArea.top,
    right: safeArea.right,
    bottom: safeArea.bottom,
  );
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: disableAnimations);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  GoRoute destination(String path, String name) => GoRoute(
        path: path,
        name: name,
        builder: (_, s) => Scaffold(body: Text('abriu ${s.uri}')),
      );
  final router = GoRouter(
    initialLocation: AppRoutes.classDirectory,
    routes: [
      GoRoute(
        path: AppRoutes.classDirectory,
        name: AppRouteNames.classDirectory,
        builder: (_, _) => const ClassDirectoryPage(),
      ),
      GoRoute(
        path: AppRoutes.discover,
        builder: (_, _) => const Scaffold(body: Text('aba Jogar')),
      ),
      destination(
        AppRoutes.classDirectoryArena,
        AppRouteNames.classDirectoryArena,
      ),
      destination(
        AppRoutes.classDirectoryCenter,
        AppRouteNames.classDirectoryCenter,
      ),
      destination(
        AppRoutes.athleteTrainingProfessorProfile,
        AppRouteNames.athleteTrainingProfessorProfile,
      ),
    ],
  );
  addTearDown(router.dispose);

  final container = ProviderContainer(
    overrides: [
      athleteSearchOriginProvider.overrideWith(
        (ref) => (
          lat: hasLocation ? -30.03 : null,
          lng: hasLocation ? -51.22 : null,
          city: 'Porto Alegre',
        ),
      ),
      athleteClassLevelProvider.overrideWith(
        (ref) => hasLevel ? (code: _mid, label: 'Intermediário') : null,
      ),
      classDirectoryProvider.overrideWith(
        (ref) => load?.call() ?? Future.value(classDirectorySample),
      ),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        routerConfig: router,
        builder: (_, child) => AppTextScale(child: child!),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return container;
}

/// A rolagem vertical da página.
ScrollPosition classDirectoryScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const Key('class-directory-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;
