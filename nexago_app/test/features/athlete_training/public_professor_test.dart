import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/toast/app_toast_dock.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/domain/public_professor.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/public_professor_repository.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/profile_photo_viewer.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_find_professor_page.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_professor_profile_page.dart';

const _ju = PublicProfessor(
  professorUid: 'uJu',
  name: 'Juliana Rocha',
  modalities: ['Beach Tennis'],
  arenas: [
    PublicProfessorArena(
      arenaId: 'cfc',
      arenaName: 'Arena CFC',
      city: 'Goiânia',
      distanceKm: 2.1,
    ),
  ],
  rating: 4.8,
  ratingCount: 12,
  priceFromReais: 120,
  acceptsPrivate: true,
  since: '2025-03-01',
  plans: [
    PublicProfessorPlan(name: 'Avulsa', kind: 'single', priceReais: 120),
    PublicProfessorPlan(
      name: 'Pacote 4',
      kind: 'package',
      priceReais: 440,
      classes: 4,
    ),
  ],
);

const _be = PublicProfessor(
  professorUid: 'uBe',
  name: 'Beto Reis',
  modalities: ['Beach Tennis'],
  arenas: [
    PublicProfessorArena(
      arenaId: 'cfc',
      arenaName: 'Arena CFC',
      city: 'Goiânia',
      distanceKm: 2.1,
    ),
  ],
  rating: 5,
  ratingCount: 1,
);

const _ca = PublicProfessor(
  professorUid: 'uCa',
  name: 'Camila Lopes',
  modalities: ['Vôlei de Praia'],
  arenas: [
    PublicProfessorArena(
      arenaId: 'sul',
      arenaName: 'Arena Sul',
      independent: true,
      distanceKm: 6.3,
    ),
  ],
);

class _FakeRepo implements PublicProfessorRepository {
  final contacts = <(String, String?)>[];
  bool alreadyRequested = false;
  ClassPresenceException? failure;

  @override
  Future<void> requestContact(String professorUid, {String? message}) async {
    if (alreadyRequested) {
      throw const ClassPresenceException(
        'Você já pediu contato.',
        code: 'already-exists',
      );
    }
    if (failure case final failure?) throw failure;
    contacts.add((professorUid, message));
  }

  @override
  Future<PublicProfessor> profile(
    String professorUid, {
    double? lat,
    double? lng,
  }) => throw UnimplementedError();

  @override
  Future<ProfessorSearchResult> search(ProfessorSearchQuery q) =>
      throw UnimplementedError();
}

const _gps = (lat: -16.69, lng: -49.27, city: 'Goiânia');

/// A vitrine falsa: filtra por modalidade e nome, como o servidor.
Future<ProfessorSearchResult> _search(ProfessorSearchQuery q) async =>
    ProfessorSearchResult(
      items: [
        for (final p in const [_ju, _be, _ca])
          if ((q.sport.isEmpty || p.modalities.contains(q.sport)) &&
              p.name.toLowerCase().contains(q.text.toLowerCase()))
            p,
      ],
      modalities: const ['Beach Tennis', 'Vôlei de Praia'],
    );

/// Com a fonte de teste (cada letra = 1 em) a carta não tem as medidas reais.
Future<void> _loadFonts() => Future.wait([
      (FontLoader('Sora')
            ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf')))
          .load(),
      (FontLoader('JetBrains Mono')
            ..addFont(rootBundle
                .load('assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf')))
          .load(),
    ]);

void main() {
  setUpAll(_loadFonts);

  test('lê a resposta do servidor e os rótulos', () {
    final p = PublicProfessor.fromMap({
      'professorUid': 'uJu',
      'name': 'Juliana',
      'modalities': ['Beach Tennis'],
      'arenas': [
        {
          'arenaId': 'cfc',
          'arenaName': 'Arena CFC',
          'relationshipType': 'INDEPENDENT',
          'distanceKm': 2.1,
        },
      ],
      'rating': 4.5,
      'ratingCount': 2,
      'plans': [
        {'name': 'Avulsa', 'kind': 'single', 'priceReais': 130},
      ],
      'isMyProfessor': true,
    });
    expect(p.arenas.single.independent, isTrue);
    expect(p.plans.single.priceReais, 130.0);
    expect(p.isMyProfessor, isTrue);
    expect(professorDistanceLabel(2.1), '2,1 km');
    expect(professorDistanceLabel(0.45), '450 m');
    expect(professorRatingLabel(4.8), '4,8');
    expect(professorSinceLabel('2025-03-01'), 'desde mar 2025');
    expect(professorRatingCountNoun(1), 'avaliação de aula');
    expect(professorRatingCountNoun(0), 'avaliações de aula');
  });

  test('nome em duas linhas', () {
    expect(professorNameLines('Bruna Azevedo'), (
      first: 'Bruna',
      rest: 'Azevedo',
    ));
    expect(professorNameLines(' Ana  de Souza Lima '), (
      first: 'Ana',
      rest: 'de Souza Lima',
    ));
    expect(professorNameLines('Bruna'), (first: 'Bruna', rest: ''));
  });

  test('apoio do plano não repete o nome', () {
    String support(String name, String kind, [int? classes]) =>
        professorPlanSupport(
          PublicProfessorPlan(
            name: name,
            kind: kind,
            priceReais: 1,
            classes: classes,
          ),
        );
    expect(support('Aula avulsa', 'single', 1), '1 aula');
    expect(support('Pacote', 'package', 4), '4 aulas');
    expect(support('Mensal', 'monthly', 8), '8 aulas por mês');
    expect(support('Mensal', 'monthly'), 'por mês');
    expect(support('Avulsa', 'single'), '');
    expect(support('Pacote 4 aulas', 'package', 4), '');
    expect(support('PACOTE 4 AULAS', 'package', 4), '');
    expect(support('Plano 8 aulas', 'monthly', 8), 'por mês');
    // "14 aulas" não diz "4 aulas".
    expect(support('De 14 aulas', 'package', 4), '4 aulas');
  });

  test('valor do plano', () {
    expect(professorPlanPrice(90), '90');
    expect(professorPlanPrice(89.9), '89,90');
    expect(professorPlanPrice(1250), '1.250');
    expect(professorPlanPrice(1250.5), '1.250,50');
  });

  Future<(GoRouter, _FakeRepo)> pump(
    WidgetTester tester, {
    required String location,
    PublicProfessor profile = _ju,
    _FakeRepo? repo,
    ({double? lat, double? lng, String city}) origin = _gps,
    Size size = const Size(400, 1200),
    double textScale = 1,
    Future<ProfessorSearchResult> Function(ProfessorSearchQuery q)? search,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final fake = repo ?? _FakeRepo();
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: AppRoutes.athleteTrainingFindProfessor,
          name: AppRouteNames.athleteTrainingFindProfessor,
          builder: (_, _) => const AthleteTrainingFindProfessorPage(),
        ),
        GoRoute(
          path: AppRoutes.athleteTrainingProfessorProfile,
          name: AppRouteNames.athleteTrainingProfessorProfile,
          builder: (_, s) => AthleteTrainingProfessorProfilePage(
            professorUid: s.pathParameters['professorUid']!,
          ),
        ),
        GoRoute(
          path: AppRoutes.arenaDetail,
          name: AppRouteNames.arenaDetail,
          builder: (_, s) =>
              Scaffold(body: Text('arena ${s.pathParameters['arenaId']}')),
        ),
        GoRoute(
          path: AppRoutes.athletePrivateLessonBook,
          name: AppRouteNames.athletePrivateLessonBook,
          builder: (_, s) => Scaffold(
            body: Text('agendar ${s.pathParameters['professorUid']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        athleteSearchOriginProvider.overrideWith((ref) => origin),
        professorSearchProvider
            .overrideWith((ref, q) => (search ?? _search)(q)),
        publicProfessorProvider.overrideWith((ref, id) async => profile),
        publicProfessorRepositoryProvider.overrideWithValue(fake),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.dark,
        routerConfig: router,
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return (router, fake);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  group('T13 · Encontrar professor', () {
    Finder k(String key) => find.byKey(Key('find-professor-$key'));
    const location = AppRoutes.athleteTrainingFindProfessor;

    String counter(WidgetTester tester) =>
        tester.widget<Text>(k('counter')).textSpan!.toPlainText();

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await settle(tester);
    }

    testWidgets('mostra uma carta por vez e a próxima espiando',
        (tester) async {
      await pump(tester, location: location);
      expect(counter(tester), '1 de 3');
      expect(k('uJu'), findsOneWidget);
      expect(k('uBe'), findsOneWidget);
      expect(k('uCa'), findsNothing);
      expect(find.text('4,8', findRichText: true), findsOneWidget);
      expect(find.text('R\$ 120'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Juliana Rocha, nota 4,8, 12 avaliações, Beach Tennis, '
          'Arena CFC a 2,1 km, a partir de R\$\u00A0120, Equipe da arena',
        ),
        findsOneWidget,
      );
    });

    testWidgets('troca de carta deslizando', (tester) async {
      await pump(tester, location: location);
      await tester.fling(k('uJu'), const Offset(-250, 0), 1200);
      await settle(tester);
      expect(counter(tester), '2 de 3');
      await tester.fling(k('uBe'), const Offset(250, 0), 1200);
      await settle(tester);
      expect(counter(tester), '1 de 3');
    });

    testWidgets('troca de carta pelas setas, pela que espia e pela trilha',
        (tester) async {
      await pump(tester, location: location);
      await tap(tester, k('previous'));
      expect(counter(tester), '1 de 3');
      await tap(tester, k('next'));
      expect(counter(tester), '2 de 3');
      await tester.tapAt(const Offset(390, 400));
      await settle(tester);
      expect(counter(tester), '3 de 3');
      expect(k('contact-uCa'), findsOneWidget);
      await tap(tester, k('next'));
      expect(counter(tester), '3 de 3');
      await tap(tester, k('mini-uJu'));
      expect(counter(tester), '1 de 3');
      expect(tester.getTopLeft(k('uJu')).dx, closeTo(16, 0.5));
    });

    testWidgets('arrastar pela trilha percorre as cartas', (tester) async {
      await pump(tester, location: location);
      final gesture =
          await tester.startGesture(tester.getCenter(k('mini-uJu')));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.moveTo(tester.getCenter(k('mini-uCa')));
      await gesture.up();
      await settle(tester);
      expect(counter(tester), '3 de 3');
      expect(tester.getTopLeft(k('uCa')).dx, closeTo(16, 0.5));
    });

    testWidgets('segurar o baralho no meio da viagem fica na carta parada',
        (tester) async {
      await pump(tester, location: location);
      await tester.tap(k('mini-uCa'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final gesture = await tester.startGesture(const Offset(200, 400));
      await gesture.moveBy(const Offset(40, 0));
      await gesture.moveBy(const Offset(260, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await settle(tester);
      final at = int.parse(counter(tester).split(' ').first) - 1;
      expect(at, lessThan(2));
      expect(tester.getTopLeft(k(['uJu', 'uBe', 'uCa'][at])).dx,
          closeTo(16, 0.5));
    });

    testWidgets('com "reduzir movimento" a carta troca sem animação',
        (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pump(tester, location: location);
      await tester.tap(k('mini-uCa'));
      await tester.pump();
      await tester.pump();
      expect(tester.getTopLeft(k('uCa')).dx, closeTo(16, 0.5));
      expect(counter(tester), '3 de 3');
    });

    testWidgets('filtrar volta para a primeira carta e mantém as opções',
        (tester) async {
      await pump(tester, location: location);
      await tap(tester, k('next'));
      await tap(tester, k('sport-Beach Tennis'));
      expect(counter(tester), '1 de 2');
      await tap(tester, k('sport-Vôlei de Praia'));
      expect(counter(tester), '1 de 1');
      expect(k('uJu'), findsNothing);
      expect(k('uCa'), findsOneWidget);
      expect(k('sport-Beach Tennis'), findsOneWidget);
      await tap(tester, k('sport-all'));
      expect(counter(tester), '1 de 3');
    });

    testWidgets('mais de três modalidades rolam na horizontal',
        (tester) async {
      await pump(
        tester,
        location: location,
        search: (q) async => const ProfessorSearchResult(
          items: [_ju],
          modalities: ['A', 'B', 'C', 'D', 'E', 'F'],
        ),
      );
      expect(tester.getTopLeft(k('sport-F')).dx, greaterThan(400));
      await tester.drag(k('sport-B'), const Offset(-300, 0));
      await settle(tester);
      expect(tester.getTopRight(k('sport-F')).dx, lessThan(400));
    });

    testWidgets('busca com espera de 400 ms e fechar limpa', (tester) async {
      final asked = <String>[];
      await pump(
        tester,
        location: location,
        search: (q) {
          asked.add(q.text);
          return _search(q);
        },
      );
      await tap(tester, k('search-open'));
      expect(k('sport-all'), findsNothing);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(k('search'), 'cam');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(k('search'), 'camila');
      await tester.pump(const Duration(milliseconds: 399));
      expect(asked, ['']);
      await tester.pump(const Duration(milliseconds: 1));
      await settle(tester);
      expect(asked, ['', 'camila']);
      expect(counter(tester), '1 de 1');
      expect(k('uCa'), findsOneWidget);

      await tap(tester, k('search-close'));
      expect(k('search'), findsNothing);
      expect(k('sport-all'), findsOneWidget);
      expect(counter(tester), '1 de 3');
    });

    testWidgets('com o teclado aberto a doca fica acima dele', (tester) async {
      await pump(tester, location: location, size: const Size(375, 667));
      await tap(tester, k('search-open'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await settle(tester);
      expect(tester.getBottomLeft(k('search-close')).dy,
          lessThanOrEqualTo(667 - 260));
      expect(k('trail'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pedir contato: folha, envio e "Contato pedido"',
        (tester) async {
      final (_, repo) = await pump(tester, location: location);
      await tap(tester, k('contact-uJu'));
      expect(find.text('Pedir contato\na Juliana'), findsOneWidget);
      expect(
        find.text('Juliana recebe seu perfil e decide se convida você.'),
        findsOneWidget,
      );
      await tester.enterText(
          find.byKey(const Key('professor-contact-message')), 'Quero aula');
      await tap(tester, find.byKey(const Key('professor-contact-send')));
      expect(repo.contacts, [('uJu', 'Quero aula')]);
      expect(find.text('Contato pedido'), findsOneWidget);
      expect(find.text('Aguardando Juliana'), findsOneWidget);
      expect(k('contact-uJu'), findsNothing);
      expect(k('contact-uBe'), findsOneWidget);
    });

    testWidgets('fechar a folha não pede contato', (tester) async {
      final (_, repo) = await pump(tester, location: location);
      await tap(tester, k('contact-uJu'));
      await tap(tester, find.byIcon(Icons.close_rounded));
      expect(repo.contacts, isEmpty);
      expect(k('contact-uJu'), findsOneWidget);
    });

    testWidgets('contato já pedido antes também marca a carta',
        (tester) async {
      await pump(
        tester,
        location: location,
        repo: _FakeRepo()..alreadyRequested = true,
      );
      await tap(tester, k('contact-uJu'));
      await tap(tester, find.byKey(const Key('professor-contact-send')));
      expect(find.text('Você já pediu contato.'), findsOneWidget);
      expect(find.text('Contato pedido'), findsOneWidget);
    });

    testWidgets('já é aluno: mostra a mensagem do servidor', (tester) async {
      await pump(
        tester,
        location: location,
        repo: _FakeRepo()
          ..failure = const ClassPresenceException(
            'Você já é aluno deste professor.',
            code: 'failed-precondition',
          ),
      );
      await tap(tester, k('contact-uJu'));
      await tap(tester, find.byKey(const Key('professor-contact-send')));
      expect(find.text('Você já é aluno deste professor.'), findsOneWidget);
      expect(find.text('Contato pedido'), findsNothing);
      expect(k('contact-uJu'), findsOneWidget);
    });

    testWidgets('"Ver perfil" e o corpo da carta abrem o perfil',
        (tester) async {
      final (router, _) = await pump(tester, location: location);
      await tap(tester, k('profile-uJu'));
      expect(router.state.uri.path, '/treinos/professor/uJu');
      router.pop();
      await settle(tester);
      await tap(tester, k('next'));
      await tap(tester, k('uBe'));
      expect(router.state.uri.path, '/treinos/professor/uBe');
    });

    testWidgets('vazio oferece limpar a busca', (tester) async {
      await pump(tester, location: location);
      await tap(tester, k('search-open'));
      await tester.enterText(k('search'), 'zzz');
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(k('empty'), findsOneWidget);
      expect(find.text('Nenhum professor encontrado.'), findsOneWidget);
      expect(counter(tester), 'Sem resultado');
      await tap(tester, k('clear'));
      expect(k('empty'), findsNothing);
      expect(counter(tester), '1 de 3');
    });

    testWidgets('erro tenta de novo', (tester) async {
      var fails = true;
      await pump(
        tester,
        location: location,
        search: (q) => fails ? Future.error('sem rede') : _search(q),
      );
      expect(find.text('Não foi possível buscar professores.'), findsOneWidget);
      fails = false;
      await tap(tester, k('retry'));
      expect(k('retry'), findsNothing);
      expect(counter(tester), '1 de 3');
    });

    testWidgets('sem GPS: cidade no lugar da distância e o convite',
        (tester) async {
      const arena = PublicProfessorArena(
        arenaId: 'cfc',
        arenaName: 'Arena CFC',
        city: 'Goiânia',
      );
      await pump(
        tester,
        location: location,
        origin: (lat: null, lng: null, city: ''),
        search: (q) async => const ProfessorSearchResult(items: [
          PublicProfessor(professorUid: 'a', name: 'Ana', arenas: [arena]),
        ]),
      );
      expect(find.text('Goiânia'), findsOneWidget);
      expect(find.textContaining('km'), findsNothing);
      expect(k('note'), findsOneWidget);
    });

    testWidgets('com GPS não há convite', (tester) async {
      await pump(tester, location: location);
      expect(k('note'), findsNothing);
      expect(find.text('2,1 km'), findsWidgets);
    });

    Rect rectOf(WidgetTester tester, String key) => tester.getRect(k(key));

    void expectWholeButtons(WidgetTester tester, String uid) {
      final card = rectOf(tester, uid);
      for (final button in ['contact', 'profile']) {
        final rect = rectOf(tester, '$button-$uid');
        expect(rect.height, 56);
        expect(rect.top, greaterThanOrEqualTo(card.top));
        expect(rect.bottom, lessThanOrEqualTo(card.bottom));
        expect(k('$button-$uid').hitTestable(), findsOneWidget);
      }
    }

    testWidgets('botões inteiros em 375×667 com o teclado aberto',
        (tester) async {
      for (final scale in [1.0, 1.3]) {
        await pump(
          tester,
          location: location,
          size: const Size(375, 667),
          textScale: scale,
        );
        await tap(tester, k('search-open'));
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await settle(tester);
        expectWholeButtons(tester, 'uJu');
        expect(rectOf(tester, 'uJu').bottom,
            lessThan(rectOf(tester, 'search-close').top));
        expect(tester.takeException(), isNull);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('botões inteiros com o celular deitado (844×390)',
        (tester) async {
      await pump(tester, location: location, size: const Size(844, 390));
      await settle(tester);
      expectWholeButtons(tester, 'uJu');
      expect(find.text('Juliana Rocha'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem altura para a nota gigante, ela vai ao lado do vínculo',
        (tester) async {
      await pump(
        tester,
        location: location,
        size: const Size(375, 667),
        textScale: 1.3,
      );
      await settle(tester);
      expect(k('rating-uJu'), findsNothing);
      expect(k('reviews-uJu'), findsNothing);
      expect(k('rating-small-uJu'), findsOneWidget);
      final initials = tester.getRect(find.descendant(
        of: k('uJu'),
        matching: find.text('JR'),
      ));
      // A linha das iniciais tem 92 de altura; os 16 de cima são vazios.
      expect(
        initials.top +
            initials.height * 16 / 92 -
            rectOf(tester, 'rating-small-uJu').bottom,
        greaterThanOrEqualTo(8),
      );
      for (final text in ['Juliana', 'Rocha']) {
        final rect = tester.getRect(
            find.descendant(of: k('uJu'), matching: find.text(text)));
        expect(rect.overlaps(initials), isFalse);
      }
      expectWholeButtons(tester, 'uJu');
    });

    testWidgets('nota gigante com folga do vínculo e das iniciais',
        (tester) async {
      for (final size in const [Size(375, 667), Size(390, 844)]) {
        await pump(tester, location: location, size: size);
        await settle(tester);
        final link = tester.getRect(find.descendant(
          of: k('uJu'),
          matching: find.text('Equipe da arena'),
        ));
        final rating = rectOf(tester, 'rating-uJu');
        expect(rating.top - link.bottom, greaterThanOrEqualTo(8));
        // A linha das iniciais tem 92 de altura; os 14 de baixo são vazios.
        final initials = tester.getRect(
            find.descendant(of: k('uJu'), matching: find.text('JR')));
        final glyphBottom = initials.bottom - initials.height * 14 / 92;
        expect(rectOf(tester, 'reviews-uJu').top - glyphBottom,
            greaterThanOrEqualTo(8));
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final (size, scale) in [
      (const Size(375, 667), 1.0),
      (const Size(375, 667), 1.3),
      (const Size(320, 568), 2.0),
      (const Size(844, 390), 1.0),
      (const Size(1024, 1366), 1.3),
    ]) {
      testWidgets('não estoura em $size com fonte ${scale}x', (tester) async {
        await pump(tester, location: location, size: size, textScale: scale);
        await tap(tester, k('next'));
        await tap(tester, k('next'));
        expect(counter(tester), '3 de 3');
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('T11 · quem não é aluno pede contato com mensagem', (
    tester,
  ) async {
    final (_, repo) = await pump(tester, location: '/treinos/professor/uJu');
    expect(find.text('Juliana'), findsOneWidget);
    expect(find.text('Rocha'), findsOneWidget);
    expect(find.text('4,8'), findsOneWidget);
    expect(find.text('avaliações de aula'), findsOneWidget);
    expect(find.text('2,1'), findsOneWidget);
    expect(find.text('EQUIPE DA ARENA'), findsOneWidget);
    expect(find.text('Beach Tennis · desde mar 2025'), findsOneWidget);
    expect(
      find.byKey(const Key('professor-profile-arena-cfc')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('professor-profile-plans')), findsOneWidget);
    expect(find.byKey(const Key('professor-profile-message')), findsNothing);

    await tester.tap(find.byKey(const Key('professor-profile-contact')));
    await settle(tester);
    await tester.enterText(
      find.byKey(const Key('professor-contact-message')),
      'Quero aula',
    );
    await tester.tap(find.byKey(const Key('professor-contact-send')));
    await settle(tester);
    expect(repo.contacts, [('uJu', 'Quero aula')]);
    expect(find.text('Contato pedido'), findsOneWidget);
  });

  testWidgets('T11 · contato já pedido fica desligado', (tester) async {
    await pump(
      tester,
      location: '/treinos/professor/uJu',
      profile: _ju.copyWith(contactRequested: true),
    );
    expect(find.text('Contato pedido'), findsOneWidget);
    expect(find.text('Pedir contato'), findsNothing);
    await tester.tap(find.byKey(const Key('professor-profile-contact')));
    await settle(tester);
    expect(find.byKey(const Key('professor-contact-send')), findsNothing);
  });

  testWidgets('T11 · o aviso do app pousa acima dos botões da doca', (
    tester,
  ) async {
    await pump(tester, location: '/treinos/professor/uJu');
    // Botão de 58 e 16 de respiro até a base, sem área segura no teste.
    expect(AppToastDock.instance.barTopFromBottom, 74);

    // Com a folha por cima, os botões deixam de ser a referência.
    await tester.tap(find.byKey(const Key('professor-profile-contact')));
    await settle(tester);
    expect(AppToastDock.instance.barTopFromBottom, isNull);
  });

  testWidgets('T11 · servidor diz que já foi pedido: marca como pedido', (
    tester,
  ) async {
    await pump(
      tester,
      location: '/treinos/professor/uJu',
      repo: _FakeRepo()..alreadyRequested = true,
    );
    await tester.tap(find.byKey(const Key('professor-profile-contact')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('professor-contact-send')));
    await settle(tester);
    expect(find.text('Você já pediu contato.'), findsOneWidget);
    expect(find.text('Contato pedido'), findsOneWidget);
  });

  testWidgets('T11 · com "reduzir movimento" a folha abre e envia', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final (_, repo) = await pump(tester, location: '/treinos/professor/uJu');
    await tester.tap(find.byKey(const Key('professor-profile-contact')));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('professor-contact-send')));
    await settle(tester);
    expect(repo.contacts, [('uJu', '')]);
    expect(find.text('Contato pedido'), findsOneWidget);
  });

  testWidgets('T11 · o teclado não cobre o botão de enviar', (tester) async {
    await pump(
      tester,
      location: '/treinos/professor/uJu',
      size: const Size(390, 700),
    );
    await tester.tap(find.byKey(const Key('professor-profile-contact')));
    await settle(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await settle(tester);
    final send = tester.getRect(
      find.byKey(const Key('professor-contact-send')),
    );
    expect(send.bottom, lessThanOrEqualTo(400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('T11 · ao rolar, a capa vira barra com nome e nota', (
    tester,
  ) async {
    await pump(
      tester,
      location: '/treinos/professor/uJu',
      size: const Size(390, 844),
    );
    const barName = Key('professor-profile-bar-name');
    double pillOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byKey(const Key('professor-profile-bar-rating')),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    expect(find.byKey(barName), findsNothing);
    expect(pillOpacity(), 0);
    final open = tester.getRect(
      find.byKey(const Key('professor-profile-rating')),
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(barName)).data, 'Juliana Rocha');
    expect(find.text('Juliana'), findsNothing);
    expect(pillOpacity(), 1);
    // A nota da capa encolheu e pousou dentro do selo.
    final landed = tester.getRect(
      find.byKey(const Key('professor-profile-rating')),
    );
    final pill = tester.getRect(
      find.byKey(const Key('professor-profile-bar-rating')),
    );
    expect(landed.height, lessThan(open.height / 4));
    expect(pill.contains(landed.center), isTrue);
  });

  testWidgets('T11 · toque na arena abre a arena', (tester) async {
    final (router, _) = await pump(tester, location: '/treinos/professor/uJu');
    await tester.tap(find.byKey(const Key('professor-profile-arena-cfc')));
    await settle(tester);
    expect(router.state.uri.path, '/arena/cfc');
  });

  testWidgets(
    'T11 · arena sem distância mostra a cidade; sem as duas, só ela',
    (tester) async {
      await pump(
        tester,
        location: '/treinos/professor/uJu',
        theme: AppTheme.light,
        profile: const PublicProfessor(
          professorUid: 'uJu',
          name: 'Ju',
          arenas: [
            PublicProfessorArena(
              arenaId: 'a',
              arenaName: 'Arena A',
              city: 'Goiânia',
            ),
            PublicProfessorArena(
              arenaId: 'b',
              arenaName: 'Arena B',
              independent: true,
            ),
          ],
        ),
      );
      expect(find.text('Goiânia'), findsOneWidget);
      expect(find.text('km'), findsNothing);
      expect(find.text('INDEPENDENTE'), findsOneWidget);
      // Sem a coluna da esquerda, o nome encosta na margem da seção.
      expect(
        tester.getTopLeft(find.text('Arena B')).dx,
        tester.getTopLeft(find.text('Onde dá aula')).dx,
      );
      expect(find.byKey(const Key('professor-profile-plans')), findsNothing);
    },
  );

  testWidgets('T11 · toque na foto amplia', (tester) async {
    await pump(
      tester,
      location: '/treinos/professor/uJu',
      profile: const PublicProfessor(
        professorUid: 'uJu',
        name: 'Juliana Rocha',
        photoUrl: 'https://exemplo.test/ju.png',
      ),
    );
    await tester.tapAt(
      tester.getCenter(find.bySemanticsLabel('Ver foto de Juliana Rocha')),
    );
    await settle(tester);
    expect(find.byType(ProfilePhotoViewer), findsOneWidget);
  });

  testWidgets('T11 · nome longo e letra em 200% não estouram a tela', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pump(
      tester,
      location: '/treinos/professor/uJu',
      size: const Size(320, 640),
      profile: PublicProfessor(
        professorUid: 'uJu',
        name: 'Maximiliano Cavalcanti de Albuquerque',
        modalities: const ['Vôlei de Praia', 'Beach Tennis'],
        arenas: _ju.arenas,
        plans: _ju.plans,
        rating: 5,
        ratingCount: 1,
        since: '2025-03-01',
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('T11 · aluno sem particular aberta só vê Mensagem', (
    tester,
  ) async {
    await pump(
      tester,
      location: '/treinos/professor/uJu',
      profile: const PublicProfessor(
        professorUid: 'uJu',
        name: 'Juliana Rocha',
        isMyProfessor: true,
      ),
    );
    expect(find.byKey(const Key('professor-profile-message')), findsOneWidget);
    expect(find.byKey(const Key('professor-profile-book')), findsNothing);
    expect(find.byKey(const Key('professor-profile-contact')), findsNothing);
  });

  testWidgets('T11 · aluno vê Mensagem e Agendar', (tester) async {
    final (router, _) = await pump(
      tester,
      location: '/treinos/professor/uJu',
      profile: PublicProfessor.fromMap({
        'professorUid': 'uJu',
        'name': 'Juliana Rocha',
        'acceptsPrivate': true,
        'isMyProfessor': true,
      }),
    );
    expect(find.byKey(const Key('professor-profile-mine')), findsOneWidget);
    expect(find.byKey(const Key('professor-profile-contact')), findsNothing);
    expect(find.text('Sem avaliações ainda'), findsOneWidget);
    expect(find.byKey(const Key('professor-profile-bar-rating')), findsNothing);
    expect(find.byKey(const Key('professor-profile-message')), findsOneWidget);
    await tester.tap(find.byKey(const Key('professor-profile-book')));
    await settle(tester);
    expect(router.state.uri.path, '/particulares/agendar/uJu');
  });
}
