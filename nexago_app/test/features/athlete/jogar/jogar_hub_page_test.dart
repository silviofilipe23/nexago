import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_widget_snapshot.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_hub_badges_provider.dart';
import 'package:nexago_app/features/athlete/presentation/jogar/jogar_hub_page.dart';
import 'package:nexago_app/features/athlete/presentation/jogar/widgets/jogar_glass.dart';

import 'jogar_hub_test_support.dart';

Future<ProviderContainer> _pumpHub(
  WidgetTester tester, {
  bool friendlyMatchEnabled = true,
  AgendaWidgetEntry? nextGame,
  JogarHubBadges badges = const JogarHubBadges(),
  List<ArenaListItem> favorites = const [],
  AthleteProfile? profile,
  Brightness brightness = Brightness.dark,
  Size surfaceSize = const Size(430, 1600),
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  return pumpJogarHub(
    tester,
    friendlyMatchEnabled: friendlyMatchEnabled,
    nextGame: nextGame,
    badges: badges,
    favorites: favorites,
    profile: profile,
    brightness: brightness,
  );
}

const _goiania = AthleteProfile(
  id: 'me',
  name: 'Atleta',
  sport: '',
  level: '',
  city: 'Goiânia',
);

const _phone = Size(390, 844);
const _tablet = Size(900, 1400);

const _allBadges = JogarHubBadges(
  courts: '12 arenas',
  tournaments: '2 inscrições abertas',
  clubinho: '3 abertos',
  boraJogar: '2 pendentes',
);

ArenaListItem _arena(String id, String name) => ArenaListItem(
      id: id,
      name: name,
      locationLabel: 'Goiânia',
      pricePerHourReais: 80,
    );

final _nextGame = AgendaWidgetEntry(
  id: 'b1',
  label: 'Reserva',
  title: 'Arena Maré',
  detail: 'Quadra 2',
  startsAt: DateTime(2026, 12, 26, 19),
  endsAt: DateTime(2026, 12, 26, 20),
  allDay: false,
  color: Colors.blue,
);

ScrollController _scrollOf(ProviderContainer container) => container
    .read(athleteShellScrollRegistryProvider)
    .controllerFor(athleteShellJogarTabIndex);

/// 0 = cabeçalho aberto, 1 = cápsula.
double _capsuleStrength(WidgetTester tester) =>
    tester.widget<JogarGlass>(find.byKey(const Key('jogar-capsule'))).strength;

SystemUiOverlayStyle _statusBarStyle(WidgetTester tester) => tester
    .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.descendant(
        of: find.byType(JogarHubPage),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      ),
    )
    .single
    .value;

void main() {
  setUpAll(setUpJogarHubTests);

  testWidgets('mostra os quatro jeitos principais, a lista e as favoritas', (
    tester,
  ) async {
    await _pumpHub(tester, badges: _allBadges);

    expect(find.text('Jogar'), findsOneWidget);
    for (final key in [
      'jogar-door-courts',
      'jogar-door-clubinho',
      'jogar-door-boraJogar',
      'jogar-door-tournaments',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    for (final badge in [
      '12 arenas',
      '2 inscrições abertas',
      '3 abertos',
      '2 pendentes',
    ]) {
      expect(find.text(badge), findsOneWidget, reason: badge);
    }
    expect(find.text('Mais jeitos de jogar'), findsOneWidget);
    expect(find.byKey(const Key('jogar-more-classes')), findsOneWidget);
    expect(find.byKey(const Key('jogar-more-favoriteArenas')), findsNothing);
    expect(find.byKey(const Key('jogar-favorites')), findsOneWidget);
    // Sem nada marcado, a faixa do próximo jogo some.
    expect(find.byKey(const Key('jogar-next-game')), findsNothing);
  });

  testWidgets('sem dado ao vivo, os cards ficam sem selo', (tester) async {
    await _pumpHub(tester);

    // Todo selo começa pelo número ("12 arenas", "2 pendentes").
    expect(find.textContaining(RegExp(r'^\d')), findsNothing);
  });

  group('leitor de tela', () {
    testWidgets('lê título, selo e descrição de cada porta', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpHub(tester, badges: _allBadges);

      for (final label in [
        'Reservar quadra, 12 arenas. Arenas e horários perto de você',
        'Torneios e ligas, 2 inscrições abertas. Chaves e competições ativas',
        'Clubinho, 3 abertos. Entre na lista',
        'Bora Jogar, 2 pendentes. Chame atletas',
      ]) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(isButton: true, hasTapAction: true),
          reason: label,
        );
      }
      handle.dispose();
    });

    testWidgets('lê o próximo jogo com quanto falta', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpHub(tester, nextGame: _nextGame);

      expect(
        find.bySemanticsLabel(
          'Seu próximo jogo, em 2h20. Sábado 26, Arena Maré. '
          'Reserva · 19h às 20h',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('favoritas', () {
    testWidgets('viram ladrilhos e o cabeçalho abre a lista toda', (
      tester,
    ) async {
      await _pumpHub(tester, favorites: [_arena('goyaz', 'Arena Goyaz')]);

      expect(find.byKey(const Key('jogar-favorite-goyaz')), findsOneWidget);
      expect(find.text('Arena Goyaz'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('jogar-favorites-all')));
      await tester.tap(find.byKey(const Key('jogar-favorites-all')));
      await tester.pumpAndSettle();

      expect(find.text('todas as favoritas'), findsOneWidget);
    });

    testWidgets('o ladrilho abre a arena', (tester) async {
      await _pumpHub(tester, favorites: [_arena('goyaz', 'Arena Goyaz')]);

      await tester.tap(find.byKey(const Key('jogar-favorite-goyaz')));
      await tester.pumpAndSettle();

      expect(find.text('detalhe da arena'), findsOneWidget);
    });

    testWidgets('cabem duas no celular e três no tablet', (tester) async {
      final arenas = [for (var i = 0; i < 4; i++) _arena('a$i', 'Arena $i')];

      await _pumpHub(tester, favorites: arenas);
      expect(find.byKey(const Key('jogar-favorite-a1')), findsOneWidget);
      expect(find.byKey(const Key('jogar-favorite-a2')), findsNothing);

      await tester.binding.setSurfaceSize(_tablet);
      await tester.pump();
      expect(find.byKey(const Key('jogar-favorite-a2')), findsOneWidget);
      expect(find.byKey(const Key('jogar-favorite-a3')), findsNothing);
    });

    testWidgets('sem nenhuma, explica como salvar', (tester) async {
      await _pumpHub(tester);

      expect(
        find.text('Toque no coração de uma arena para salvar aqui'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a lupa abre o mapa de quadras', (tester) async {
    final container = await _pumpHub(tester);

    await tester.tap(find.byKey(const Key('jogar-search')));
    await tester.pump();

    expect(container.read(jogarTabViewProvider), JogarTabView.courts);
  });

  testWidgets('com Bora Jogar desligado, Aulas e treinos vira card compacto', (
    tester,
  ) async {
    await _pumpHub(tester, friendlyMatchEnabled: false);

    expect(find.byKey(const Key('jogar-door-boraJogar')), findsNothing);
    expect(find.byKey(const Key('jogar-door-classes')), findsOneWidget);
    expect(find.byKey(const Key('jogar-more-classes')), findsNothing);
  });

  group('o palco troca a aba para o mapa', () {
    testWidgets('no toque na foto', (tester) async {
      final container = await _pumpHub(tester);

      final door = tester.getRect(find.byKey(const Key('jogar-door-courts')));
      await tester.tapAt(door.topRight + const Offset(-20, 20));
      await tester.pump();

      expect(container.read(jogarTabViewProvider), JogarTabView.courts);
    });

    testWidgets('no botão laranja', (tester) async {
      final container = await _pumpHub(tester);

      await tester.tap(find.text('Arenas e horários perto de você'));
      await tester.pump();

      expect(container.read(jogarTabViewProvider), JogarTabView.courts);
    });
  });

  for (final (key, destination) in [
    ('jogar-door-tournaments', 'lista de torneios'),
    ('jogar-door-clubinho', 'lista de clubinhos'),
    ('jogar-door-boraJogar', 'hub do bora jogar'),
    ('jogar-more-classes', 'lista de aulas'),
    ('jogar-more-waitlist', 'lista de espera aberta'),
    ('jogar-more-schedulePlans', 'planos abertos'),
  ]) {
    testWidgets('$key abre $destination', (tester) async {
      await _pumpHub(tester);

      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();

      expect(find.text(destination), findsOneWidget);
    });
  }

  testWidgets('o próximo jogo aparece, diz quanto falta e leva à Agenda', (
    tester,
  ) async {
    final container = await _pumpHub(tester, nextGame: _nextGame);

    expect(find.text('Seu próximo jogo'), findsOneWidget);
    expect(find.text('Arena Maré'), findsOneWidget);
    expect(find.text('Reserva · 19h às 20h'), findsOneWidget);
    expect(find.text('SÁB'), findsOneWidget);
    expect(find.text('26'), findsOneWidget);
    expect(find.text('em'), findsOneWidget);
    expect(find.text('2h20'), findsOneWidget);

    await tester.tap(find.byKey(const Key('jogar-next-game')));
    await tester.pump();

    expect(
      container.read(athleteShellTabIndexProvider),
      athleteShellAgendaTabIndex,
    );
    expect(container.read(jogarTabViewProvider), JogarTabView.hub);
  });

  testWidgets('sem próximo jogo o palco fica do mesmo tamanho', (tester) async {
    double surfaceTop() =>
        tester.getTopLeft(find.byKey(const Key('jogar-door-tournaments'))).dy;

    await _pumpHub(tester, nextGame: _nextGame);
    final withGame = surfaceTop();
    await tester.pumpWidget(const SizedBox());
    await _pumpHub(tester);

    expect(surfaceTop(), moreOrLessEquals(withGame, epsilon: 1));
  });

  group('ao rolar', () {
    testWidgets('o cabeçalho condensa junto com o deslocamento', (
      tester,
    ) async {
      final container = await _pumpHub(
        tester,
        profile: _goiania,
        nextGame: _nextGame,
        surfaceSize: _phone,
      );
      final scroll = _scrollOf(container);
      final openWidth = tester.getRect(find.text('Jogar')).width;
      expect(_capsuleStrength(tester), 0);

      scroll.jumpTo(24);
      await tester.pump();
      expect(_capsuleStrength(tester), moreOrLessEquals(0.5));

      scroll.jumpTo(300);
      await tester.pump();
      expect(_capsuleStrength(tester), 1);
      final title = tester.getRect(find.text('Jogar'));
      final capsule = tester.getRect(find.byKey(const Key('jogar-capsule')));
      expect(title.width, moreOrLessEquals(openWidth / 2, epsilon: 0.5));
      expect(
        title.center.dy,
        moreOrLessEquals(capsule.center.dy, epsilon: 0.5),
      );

      scroll.jumpTo(0);
      await tester.pump();
      expect(_capsuleStrength(tester), 0);
    });

    testWidgets('a busca segue tocável com a lista ainda deslizando', (
      tester,
    ) async {
      final container = await _pumpHub(tester, surfaceSize: _phone);

      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -300),
        2000,
      );
      await tester.pump(const Duration(milliseconds: 50));
      final scroll = _scrollOf(container);
      expect(scroll.offset, greaterThan(48));
      expect(scroll.position.isScrollingNotifier.value, isTrue);

      await tester.tap(find.byKey(const Key('jogar-search')));
      await tester.pump();

      expect(container.read(jogarTabViewProvider), JogarTabView.courts);
      await tester.pumpAndSettle();
    });

    testWidgets('a cápsula não deixa o toque passar para o que está embaixo', (
      tester,
    ) async {
      final container = await _pumpHub(
        tester,
        nextGame: _nextGame,
        surfaceSize: _phone,
      );
      _scrollOf(container).jumpTo(150);
      await tester.pump();

      await tester.tapAt(
        tester.getCenter(find.byKey(const Key('jogar-capsule'))),
      );
      await tester.pumpAndSettle();

      expect(find.byType(JogarHubPage), findsOneWidget);
      expect(container.read(jogarTabViewProvider), JogarTabView.hub);
      expect(container.read(athleteShellTabIndexProvider), 0);
    });

    testWidgets('a superfície passa por cima do palco', (tester) async {
      final container = await _pumpHub(tester, surfaceSize: _phone);
      double top(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
      final gap = top('jogar-door-tournaments') - top('jogar-door-courts');

      _scrollOf(container).jumpTo(200);
      await tester.pump();

      expect(
        top('jogar-door-tournaments') - top('jogar-door-courts'),
        moreOrLessEquals(gap - 200 * 0.35, epsilon: 0.5),
      );
    });

    testWidgets('com movimento reduzido, o palco rola junto', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final container = await _pumpHub(tester, surfaceSize: _phone);
      double top(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
      final gap = top('jogar-door-tournaments') - top('jogar-door-courts');

      _scrollOf(container).jumpTo(200);
      await tester.pump();

      expect(
        top('jogar-door-tournaments') - top('jogar-door-courts'),
        moreOrLessEquals(gap, epsilon: 0.5),
      );
    });
  });

  group('barra de status', () {
    void useSafeArea(WidgetTester tester) {
      const insets = FakeViewPadding(top: 150, bottom: 102);
      tester.view.padding = insets;
      tester.view.viewPadding = insets;
      addTearDown(tester.view.reset);
    }

    testWidgets('clara sobre a foto; no tema claro, escura sobre a superfície',
        (
      tester,
    ) async {
      useSafeArea(tester);
      final container = await _pumpHub(
        tester,
        brightness: Brightness.light,
        surfaceSize: _phone,
      );
      expect(_statusBarStyle(tester).statusBarIconBrightness, Brightness.light);

      final scroll = _scrollOf(container);
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      expect(_statusBarStyle(tester).statusBarIconBrightness, Brightness.dark);
    });

    testWidgets('no tema escuro fica clara do começo ao fim', (tester) async {
      useSafeArea(tester);
      final container = await _pumpHub(tester, surfaceSize: _phone);
      expect(_statusBarStyle(tester).statusBarIconBrightness, Brightness.light);

      final scroll = _scrollOf(container);
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      expect(_statusBarStyle(tester).statusBarIconBrightness, Brightness.light);
    });
  });

  testWidgets('no tema claro a superfície clareia e o palco segue escuro', (
    tester,
  ) async {
    await _pumpHub(
      tester,
      brightness: Brightness.light,
      badges: _allBadges,
      nextGame: _nextGame,
      favorites: [_arena('goyaz', 'Arena Goyaz')],
      profile: _goiania,
    );
    expect(tester.takeException(), isNull);

    final colors = AppThemeColors.ofBrightness(Brightness.light);
    Color? colorOf(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;
    expect(colorOf('Clubinho'), colors.onSurface);
    expect(colorOf('Mais jeitos de jogar'), colors.onSurface);
    expect(colorOf('Reservar\nquadra'), colors.white);
    expect(colorOf('Arena Maré'), colors.white);
    expect(colorOf('Arena Goyaz'), colors.white);
  });

  for (final size in [_phone, const Size(320, 568), const Size(834, 1194)]) {
    for (final scale in [1.3, 2.0]) {
      testWidgets('fonte em $scale× em ${size.width.toInt()} não estoura', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final container = await _pumpHub(
          tester,
          badges: _allBadges,
          nextGame: _nextGame,
          favorites: [_arena('a', 'Arena Goyaz'), _arena('b', 'Areia Norte')],
          profile: _goiania,
          surfaceSize: size,
        );
        final scroll = _scrollOf(container);
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();

        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('alvos de toque têm pelo menos 48', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpHub(
      tester,
      nextGame: _nextGame,
      favorites: [_arena('goyaz', 'Arena Goyaz')],
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('no celular usa os textos curtos e a cidade em cima do título', (
    tester,
  ) async {
    await _pumpHub(tester, profile: _goiania);

    expect(find.text('GOIÂNIA'), findsOneWidget);
    expect(find.byKey(const Key('jogar-city')), findsNothing);
    expect(find.text('Entre na lista'), findsOneWidget);
    expect(find.text('Chame atletas'), findsOneWidget);
    expect(find.text('Chaves e competições ativas'), findsOneWidget);
    expect(find.text('Turmas e particulares'), findsOneWidget);
  });

  testWidgets('no tablet usa os textos longos e a cidade numa pílula', (
    tester,
  ) async {
    await _pumpHub(tester, profile: _goiania, surfaceSize: _tablet);

    expect(find.text('ESCOLHA COMO VOCÊ QUER JOGAR'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('jogar-city')),
        matching: find.text('Goiânia'),
      ),
      findsOneWidget,
    );
    expect(find.text('Jogo aberto: entre na lista e jogue'), findsOneWidget);
    expect(find.text('Chame atletas para uma partida'), findsOneWidget);
    expect(find.text('Chaves e suas competições ativas'), findsOneWidget);
    expect(find.text('Turmas e particulares nas arenas'), findsOneWidget);
  });

  testWidgets('sem cidade no perfil, o título leva o convite', (tester) async {
    await _pumpHub(tester);

    expect(find.text('ESCOLHA COMO VOCÊ QUER JOGAR'), findsOneWidget);
  });

  testWidgets('no tablet, Torneios fica ao lado dos dois compactos', (
    tester,
  ) async {
    await _pumpHub(tester, surfaceSize: _tablet);

    Rect rect(String name) =>
        tester.getRect(find.byKey(Key('jogar-door-$name')));
    final tournaments = rect('tournaments');
    expect(tournaments.top, greaterThanOrEqualTo(rect('courts').bottom));
    expect(rect('clubinho').left, greaterThan(tournaments.right));
    expect(rect('clubinho').top, moreOrLessEquals(tournaments.top));
    expect(rect('boraJogar').top, greaterThan(rect('clubinho').bottom));
    expect(rect('boraJogar').bottom, moreOrLessEquals(tournaments.bottom));
    // Mais jeitos de jogar em duas colunas.
    final classes = tester.getRect(find.byKey(const Key('jogar-more-classes')));
    final peladas = tester.getRect(find.byKey(const Key('jogar-more-peladas')));
    expect(classes.top, peladas.top);
    expect(peladas.left, greaterThan(classes.right));
  });

  testWidgets('no celular a foto empilha e os compactos ficam lado a lado', (
    tester,
  ) async {
    await _pumpHub(tester);

    double top(String name) =>
        tester.getTopLeft(find.byKey(Key('jogar-door-$name'))).dy;
    expect(top('tournaments'), greaterThan(top('courts')));
    expect(top('clubinho'), greaterThan(top('tournaments')));
    expect(top('clubinho'), top('boraJogar'));
    expect(
      tester.getTopLeft(find.byKey(const Key('jogar-more-peladas'))).dy,
      greaterThan(
        tester.getTopLeft(find.byKey(const Key('jogar-more-classes'))).dy,
      ),
    );
  });
}
