import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/class_directory/application/class_directory_providers.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_trial.dart';
import 'package:nexago_app/features/class_directory/infrastructure/class_directory_repository.dart';
import 'package:nexago_app/features/class_directory/presentation/class_provider_detail_page.dart';

export 'class_directory_test_support.dart' show loadClassDirectoryFonts;

const palcoCoverUrl = 'https://fotos.test/capa.webp';

/// Segunda-feira, 15:12 em São Paulo.
final palcoMonday = DateTime.utc(2026, 12, 28, 18, 12);

const _vp = 'Vôlei de praia';
const _fv = 'Futevôlei';
const _bt = 'Beach tennis';

DirectoryClass _class(
  String id,
  String name,
  String level,
  List<int> weekdays,
  String start,
  String end,
  String professor,
  String place,
  int capacity,
  int taken, {
  String? program,
}) =>
    DirectoryClass(
      classId: id,
      name: name,
      level: level,
      weekdays: weekdays,
      startTime: start,
      endTime: end,
      professorName: professor,
      place: place,
      capacity: capacity,
      taken: taken,
      programId: program,
    );

DirectoryPlan _monthly(
  String name,
  double price,
  int perWeek, {
  bool featured = false,
  List<String> programs = const [],
}) =>
    DirectoryPlan(
      name: name,
      kind: 'monthly',
      priceReais: price,
      classesPerWeek: perWeek,
      featured: featured,
      programIds: programs,
    );

/// Arena CFC do desenho; [coverUrl] nulo usa a arte padrão.
ClassProviderDetail palcoCfc(
        {String? coverUrl, String? phone = '51999990000'}) =>
    ClassProviderDetail(
      kind: ClassProviderKind.arena,
      id: 'cfc',
      name: 'Arena CFC',
      description: 'Vôlei de praia e futevôlei em três quadras de areia, do '
          'iniciante ao avançado, em turmas pequenas.',
      coverUrl: coverUrl,
      city: 'Porto Alegre',
      state: 'RS',
      sports: const [_vp, _fv],
      contactPhone: phone,
      makeupNoticeHours: 12,
      trial: const DirectoryTrial(
        note: 'Chegue 10 minutos antes. A arena empresta a bola.',
      ),
      classes: [
        _class('t1', 'Vôlei Iniciante', 'iniciante', [2, 4], '18:00', '19:00',
            'Carla Souza', 'Quadra 1', 12, 7),
        _class('t2', 'Vôlei Intermediário A', 'intermediario', [1, 5], '19:00',
            '20:30', 'Bruno Lima', 'Quadra 2', 12, 9),
        _class('t3', 'Vôlei Intermediário B', 'intermediario', [3], '19:00',
            '20:30', 'Bruno Lima', 'Quadra 2', 12, 12),
        _class('t4', 'Vôlei Avançado', 'avancado', [4], '20:00', '21:30',
            'Bruno Lima', 'Quadra 2', 10, 9),
        _class('t5', 'Futevôlei Iniciante', 'iniciante', [6], '09:00', '10:30',
            'Rafa Dias', 'Quadra 3', 10, 10),
        _class('t6', 'Vôlei Kids', 'kids', [6], '10:00', '11:00', 'Carla Souza',
            'Quadra 1', 8, 8),
      ],
      plans: [
        _monthly('Mensal 1×', 180, 1),
        _monthly('Mensal 2×', 260, 2, featured: true),
        _monthly('Mensal 3×', 330, 3),
        const DirectoryPlan(
            name: 'Aula avulsa', kind: 'single', priceReais: 60),
      ],
      professors: const [
        DirectoryStaff(name: 'Bruno Lima', professorUid: 'uBruno'),
        DirectoryStaff(name: 'Carla Souza', professorUid: 'uCarla'),
        DirectoryStaff(name: 'Rafa Dias', professorUid: 'uRafa'),
      ],
      places: const [
        DirectoryPlace(
          name: 'Arena CFC',
          address: 'Av. Beira-Rio, 1200 · Praia de Belas',
          notes: 'Estacionamento no local',
          distanceKm: 1.2,
        ),
      ],
    );

/// Arena Sul Beach do desenho: toda lotada, sem capa e sem experimental.
final ClassProviderDetail palcoSul = ClassProviderDetail(
  kind: ClassProviderKind.arena,
  id: 'sul',
  name: 'Arena Sul Beach',
  city: 'Porto Alegre',
  state: 'RS',
  sports: const [_bt, _vp],
  contactPhone: '51988880000',
  classes: [
    _class('s1', 'Beach Iniciante', 'iniciante', [1], '18:00', '19:00',
        'Lia Prates', 'Quadra 1', 8, 8),
    _class('s2', 'Beach Avançado', 'avancado', [2], '20:00', '21:00',
        'Téo Nunes', 'Quadra 2', 6, 6),
    _class('s3', 'Beach Intermediário A', 'intermediario', [3], '20:00',
        '21:00', 'Lia Prates', 'Quadra 1', 8, 8),
    _class('s4', 'Beach Intermediário B', 'intermediario', [5], '19:00',
        '20:00', 'Téo Nunes', 'Quadra 2', 8, 8),
    _class('s5', 'Vôlei Iniciante', 'iniciante', [6], '08:00', '09:30',
        'Téo Nunes', 'Quadra 3', 12, 12),
  ],
  plans: [_monthly('Mensal 1×', 160, 1), _monthly('Mensal 2×', 240, 2)],
  professors: const [
    DirectoryStaff(name: 'Lia Prates', professorUid: 'uLia'),
    DirectoryStaff(name: 'Téo Nunes', professorUid: 'uTeo'),
  ],
  places: const [
    DirectoryPlace(
      name: 'Arena Sul Beach',
      address: 'Rua da Praia, 480 · Ipanema',
      distanceKm: 3.1,
    ),
  ],
);

/// Um CT com dois programas, dois locais e o nível em texto livre.
final ClassProviderDetail palcoCenter = ClassProviderDetail(
  kind: ClassProviderKind.center,
  id: 'elv',
  name: 'CT Elevação Beach',
  description: 'Treino em grupos pequenos, com avaliação física a cada ciclo.',
  city: 'Porto Alegre',
  state: 'RS',
  sports: const [_vp],
  contactPhone: '51977770000',
  makeupNoticeHours: 6,
  programs: const [
    DirectoryProgram(programId: 'base', name: 'Formação de base'),
    DirectoryProgram(programId: 'comp', name: 'Competição'),
  ],
  classes: [
    _class('c1', 'Base manhã', 'Iniciante', [1, 3], '07:00', '08:30',
        'Nina Alves', 'Areia Norte', 12, 8,
        program: 'base'),
    _class('c2', 'Competição manhã', 'Avançado', [1, 3, 5], '06:00', '08:00',
        'Gustavo Reis', 'Areia Sul', 30, 27,
        program: 'comp'),
    _class('c3', 'Base noite', 'Intermediário A', [2, 4], '19:00', '20:30',
        'Nina Alves', 'Areia Norte', 12, 12,
        program: 'base'),
  ],
  plans: [
    _monthly('Base 2×', 240, 2, programs: ['base']),
    _monthly('Competição 3×', 480, 3, featured: true, programs: ['comp']),
  ],
  professors: const [
    DirectoryStaff(
      name: 'Gustavo Reis',
      role: 'Head coach',
      professorUid: 'uGus',
    ),
    DirectoryStaff(name: 'Nina Alves', role: 'Preparação física'),
  ],
  places: const [
    DirectoryPlace(name: 'Areia Norte', address: 'Rua das Dunas, 90'),
    DirectoryPlace(name: 'Areia Sul', address: 'Av. do Lago, 1500'),
  ],
);

/// Nomes compridos e dados pela metade: o pior caso da varredura.
final ClassProviderDetail palcoLong = ClassProviderDetail(
  kind: ClassProviderKind.center,
  id: 'longo',
  name: 'Centro de Treinamento Elevação Beach Sports do Litoral Norte',
  city: 'São José do Vale do Rio Preto',
  sports: const [_vp, _bt, _fv, 'Futebol de areia', 'Handebol de praia'],
  programs: const [
    DirectoryProgram(
      programId: 'p1',
      name: 'Formação de base e iniciação esportiva',
    ),
    DirectoryProgram(programId: 'p2', name: 'Alto rendimento'),
  ],
  classes: [
    _class(
        'l1',
        'Turma intermediária avançada de recepção e levantamento',
        'Intermediário para avançado',
        [1, 7],
        '19:00',
        '20:30',
        'Maria Aparecida do Nascimento Albuquerque',
        'Quadra central coberta',
        30,
        2),
    _class('l2', 'Aberta', 'livre', [1], '21:00', '', '', '', 0, 0),
  ],
  plans: const [
    DirectoryPlan(
      name: 'Pacote de verão com reposição livre',
      kind: 'package',
      priceReais: 1299.9,
      credits: 12,
      featured: true,
    ),
  ],
  professors: const [
    DirectoryStaff(name: 'Maria Aparecida do Nascimento Albuquerque'),
  ],
);

ProviderContainer palcoContainer({
  required Future<ClassProviderDetail> Function() load,
  String? level = 'intermediario',
  ClassDirectoryRepository? trials,
}) =>
    ProviderContainer(
      overrides: [
        classDirectoryClockProvider.overrideWithValue(() => palcoMonday),
        athleteClassLevelProvider.overrideWith(
          (ref) => level == null ? null : (code: level, label: level),
        ),
        classProviderDetailProvider.overrideWith((ref, key) => load()),
        if (trials != null)
          classDirectoryRepositoryProvider.overrideWithValue(trials)
        else
          classTrialOptionsProvider.overrideWith(
            (ref, key) async => ClassTrialOptions.fromMap({
              'booking': 'app',
              'options': [
                for (final (id, date, time) in [
                  ('t2', '2027-01-04', '19:00'),
                  ('t4', '2027-01-07', '20:00'),
                ])
                  {
                    'sessionId': 'sessao-$id',
                    'classId': id,
                    'className': id,
                    'date': date,
                    'startTime': time,
                    'spotsLeft': 1,
                  },
              ],
            }),
          ),
      ],
    );

/// Abre a página com a escala de texto do app, como no aparelho. Com [trials]
/// a experimental vem do repositório, e não do calendário fixo.
Future<GoRouter> pumpPalco(
  WidgetTester tester, {
  ClassProviderDetail? detail,
  Future<ClassProviderDetail> Function()? load,
  String? level = 'intermediario',
  Brightness brightness = Brightness.dark,
  Size size = const Size(390, 844),
  EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
  double textScale = 1,
  bool still = false,
  ClassDirectoryRepository? trials,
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
      FakeAccessibilityFeatures(disableAnimations: still);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final d = detail ?? palcoCfc();
  final container = palcoContainer(
    load: load ?? () async => d,
    level: level,
    trials: trials,
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    initialLocation:
        d.isCenter ? '/competir/aulas/ct/x' : '/competir/aulas/arena/x',
    routes: [
      for (final (path, kind) in [
        (AppRoutes.classDirectoryArena, ClassProviderKind.arena),
        (AppRoutes.classDirectoryCenter, ClassProviderKind.center),
      ])
        GoRoute(
          path: path,
          builder: (_, _) => ClassProviderDetailPage(kind: kind, id: d.id),
        ),
      GoRoute(
        path: AppRoutes.classDirectory,
        builder: (_, _) => const Scaffold(body: Text('a lista')),
      ),
      GoRoute(
        path: AppRoutes.athleteTrainingClasses,
        builder: (_, _) => const Scaffold(body: Text('meus treinos')),
      ),
      GoRoute(
        path: AppRoutes.athleteTrainingProfessorProfile,
        name: AppRouteNames.athleteTrainingProfessorProfile,
        builder: (_, s) =>
            Scaffold(body: Text('prof ${s.pathParameters['professorUid']}')),
      ),
    ],
  );
  addTearDown(router.dispose);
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
  await settlePalco(tester);
  return router;
}

/// Deixa as animações terminarem; o indicador de carregando nunca para.
Future<void> settlePalco(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// A rolagem da folha: os primeiros pontos levam ao encaixe cheio.
ScrollPosition palcoScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const Key('class-provider-detail')),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;
