import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record.dart';
import 'package:nexago_app/features/athlete/domain/athlete_podiums.dart';
import 'package:nexago_app/features/athlete/domain/athlete_privacy_preferences.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_providers.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/athlete_public_profile_page.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_avatar.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_dock.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_tab_bar.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';

import 'public_profile_test_support.dart';

const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

final _tabBar = find.byType(PublicProfileTabBar);
final _dock = find.byType(PublicProfileDock);
final _peladasTab = find.byKey(const Key('public-profile-tab-peladas'));

Finder _inDock(String text) =>
    find.descendant(of: _dock, matching: find.text(text));

AthletePrivacyPreferences _private() => const AthletePrivacyPreferences(
      profileVisibility: AthleteProfileVisibility.private,
    );

PublicProfileTab _selected(WidgetTester tester) =>
    tester.widget<PublicProfileTabBar>(_tabBar).selected;

void main() {
  setUpAll(setUpPublicProfileTests);

  late PublicProfileHarness page;

  void start(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) {
    usePublicProfileScreen(tester, size: size, textScale: textScale);
    page = PublicProfileHarness(tester);
  }

  group('folha', () {
    testWidgets('arrastar sobe a folha e recolhe a identidade na barra', (
      tester,
    ) async {
      start(tester);
      await page.open(profile: testProfile(nickname: null));
      final restTabs = tester.getTopLeft(_tabBar).dy;
      final restAvatar = tester.getRect(find.byType(PublicProfileAvatar));
      expect(page.sheet.progress, 0);

      await tester.timedDragFrom(
        tester.getCenter(find.text('Vôlei de praia')),
        const Offset(0, -420),
        const Duration(milliseconds: 250),
      );
      await page.settle();

      expect(page.sheet.progress, greaterThanOrEqualTo(1));
      final barTabs = tester.getTopLeft(_tabBar).dy;
      expect(barTabs, lessThan(restTabs - 300));
      final barAvatar = tester.getRect(find.byType(PublicProfileAvatar));
      expect(barAvatar.width, moreOrLessEquals(32, epsilon: 0.5));
      expect(barAvatar.top, lessThan(restAvatar.top));
      // O nome fica numa linha só, à direita do avatar.
      final first = tester.getRect(find.text('Rafael').first);
      final last = tester.getRect(find.text('Monteiro').first);
      expect(first.top, moreOrLessEquals(last.top, epsilon: 0.5));
      expect(first.left, greaterThan(barAvatar.right));
      expect(last.left, greaterThan(first.right));

      // Rolar o conteúdo não move mais as abas.
      await tester.dragFrom(const Offset(195, 600), const Offset(0, -300));
      await page.settle();
      expect(tester.getTopLeft(_tabBar).dy, barTabs);
    });

    testWidgets('apelido no título; nome completo só na linha pequena', (
      tester,
    ) async {
      start(tester);
      await page.open();
      final title = find.text('Rafa');
      final caption = find.text('Rafael Monteiro · Porto Alegre · RS');
      expect(find.textContaining('Rafael Monteiro'), findsOneWidget);
      // Título de uma linha: o avatar desce junto e a linha vem logo abaixo.
      final rect = tester.getRect(title);
      final avatar = tester.getRect(find.byType(PublicProfileAvatar));
      expect(rect.top - avatar.bottom, inInclusiveRange(4, 20));
      expect(tester.getRect(caption).top - rect.bottom, inInclusiveRange(0, 12));

      // Na barra fica só o apelido.
      await page.toggleSheet();
      expect(title, findsOneWidget);
      expect(
        tester
            .widget<Opacity>(
              find.ancestor(of: caption, matching: find.byType(Opacity)).first,
            )
            .opacity,
        0,
      );
    });

    testWidgets('arrastar para baixo devolve a folha ao repouso', (
      tester,
    ) async {
      start(tester);
      await page.open();
      final restTabs = tester.getTopLeft(_tabBar).dy;
      await page.toggleSheet();
      expect(page.sheet.progress, 1);

      await tester.timedDragFrom(
        const Offset(195, 400),
        const Offset(0, 420),
        const Duration(milliseconds: 250),
      );
      await page.settle(1500);

      expect(page.sheet.progress, 0);
      expect(tester.getTopLeft(_tabBar).dy, restTabs);
    });

    testWidgets('a alça abre e fecha com um toque', (tester) async {
      start(tester);
      await page.open();
      final handle = tester.getTopLeft(_tabBar) + const Offset(180, -14);
      await tester.tapAt(handle);
      await page.settle();
      expect(page.sheet.progress, 1);

      await tester.tapAt(tester.getTopLeft(_tabBar) + const Offset(180, -14));
      await page.settle();
      expect(page.sheet.progress, 0);
    });

    testWidgets('sem animações a folha salta, sem quadros no meio', (
      tester,
    ) async {
      start(tester);
      await page.open(reduceMotion: true);
      page.sheet.toggle();
      await tester.pump();
      expect(page.sheet.progress, 1);
      expect(page.sheet.motion, 0, reason: 'sem paralaxe na capa');

      await tester.tap(find.byKey(const Key('public-profile-tab-matches')));
      await tester.pump();
      expect(find.text('Open de Verão Guaíba'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('puxar no repouso relê os cinco provedores', (tester) async {
      start(tester);
      await page.open();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AthletePublicProfilePage)),
      );
      // A tela não lê a gamificação, mas a invalida para quem lê.
      final gamification = container.listen(
        gamificationSummaryByUserIdProvider(testAthleteId),
        (_, _) {},
      );
      addTearDown(gamification.close);
      await page.settle(100);
      final before = Map.of(page.loads);

      await tester.timedDragFrom(
        const Offset(195, 700),
        const Offset(0, 260),
        const Duration(milliseconds: 400),
      );
      await page.settle(1500);

      expect(before.keys, unorderedEquals(
        ['perfil', 'ranking', 'parceiros', 'partidas', 'gamificação'],
      ));
      expect(page.loads, before.map((source, n) => MapEntry(source, n + 1)));
      expect(page.sheet.progress, 0);
    });
  });

  group('abas', () {
    testWidgets('tocar troca o conteúdo e deslizar vai para a vizinha', (
      tester,
    ) async {
      start(tester);
      await page.open();
      await page.toggleSheet();
      expect(find.text('Temporada $testYear'), findsOneWidget);

      await page.tapTab('matches');
      expect(find.text('Dezembro $testYear'), findsOneWidget);
      expect(find.text('Rafael / Thiago'), findsOneWidget);
      expect(find.text('Temporada $testYear'), findsNothing);

      await page.tapTab('achievements');
      expect(find.text('Copa Litoral Norte'), findsOneWidget);

      await tester.flingFrom(
        const Offset(120, 500),
        const Offset(200, 0),
        1200,
      );
      await page.settle();
      expect(_selected(tester), PublicProfileTab.peladas);
    });

    testWidgets('Peladas só existe com pelada confirmada no ano', (
      tester,
    ) async {
      start(tester);
      await page.open(peladas: const []);
      expect(_peladasTab, findsNothing);
      expect(find.byKey(const Key('public-profile-tab-tournaments')),
          findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await page.open();
      expect(_peladasTab, findsOneWidget);
    });

    testWidgets('se as peladas somem com a aba aberta, volta à Visão geral', (
      tester,
    ) async {
      start(tester);
      final peladas = StreamController<List<SavedBookingResult>>();
      addTearDown(peladas.close);
      peladas.add(testPeladas());
      await page.open(peladasStream: peladas.stream);
      await page.toggleSheet();
      await page.tapTab('peladas');
      expect(find.text('Peladas $testYear'), findsOneWidget);

      peladas.add(const []);
      await page.settle();
      expect(_peladasTab, findsNothing);
      expect(_selected(tester), PublicProfileTab.overview);
      expect(find.text('Temporada $testYear'), findsOneWidget);
    });

    testWidgets('mensagens de vazio', (tester) async {
      start(tester);
      await page.open(
        history: const AthleteMatchHistoryBundle(
          matches: [],
          tournaments: [],
          seasonSummary: AthleteSeasonSummary(
            year: 2026,
            winRatePercent: 0,
            wins: 0,
            losses: 0,
          ),
        ),
        podiums: const [],
        awards: const [],
        professorView: true,
      );
      await page.toggleSheet();
      await page.tapTab('matches');
      expect(find.text('Nenhuma partida de torneio registrada.'),
          findsOneWidget);
      await page.tapTab('tournaments');
      expect(find.text('Nenhum torneio disputado ainda.'), findsOneWidget);
      await page.tapTab('achievements');
      expect(find.text('Ainda sem pódios em torneios.'), findsOneWidget);
    });

    testWidgets('mensagens de erro, e a temporada fica só com o ranking', (
      tester,
    ) async {
      start(tester);
      await page.open(
        loadHistory: () => Future.error(StateError('sem rede')),
        professorView: true,
      );
      await page.toggleSheet();
      expect(find.textContaining('partidas'), findsNothing);
      expect(find.text('1.840'), findsOneWidget);
      await page.tapTab('matches');
      expect(find.text('Não foi possível carregar as partidas.'),
          findsOneWidget);
      await page.tapTab('tournaments');
      expect(find.text('Não foi possível carregar os torneios.'),
          findsOneWidget);
    });
  });

  group('seguir', () {
    testWidgets('Seguir vira Seguindo; aberta a folha, a doca se guarda', (
      tester,
    ) async {
      start(tester);
      await page.open();
      page.follow.gate = Completer();
      await tester.tap(_inDock('Seguir'));
      await page.settle(300);

      // Carregando: um segundo toque não repete o pedido.
      expect(_inDock('Seguir'), findsNothing);
      expect(
        find.descendant(
          of: _dock,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      await tester.tapAt(tester.getCenter(find.byType(CircularProgressIndicator)));
      await page.settle(100);
      expect(page.follow.calls, [true]);

      page.follow.gate!.complete();
      await page.settle();
      expect(_inDock('Seguindo'), findsOneWidget);
      expect(_inDock('Seguir'), findsNothing);

      await page.toggleSheet();
      expect(_inDock('Seguindo').hitTestable(), findsNothing);
      page.follow.gate = null;
      await tester.tap(find.text('Seguindo').hitTestable());
      await page.settle();
      expect(page.follow.calls, [true, false]);
      expect(_inDock('Seguir').hitTestable(), findsOneWidget);
    });

    testWidgets('sem login avisa e não pede nada', (tester) async {
      start(tester);
      await page.open(viewerId: null);
      await tester.tap(_inDock('Seguir'));
      await page.settle(300);
      expect(find.text('Faça login para seguir atletas.'), findsOneWidget);
      expect(page.follow.calls, isEmpty);
    });

    testWidgets('com erro avisa e o botão volta', (tester) async {
      start(tester);
      await page.open();
      page.follow.fails = true;
      await tester.tap(_inDock('Seguir'));
      await page.settle(300);
      expect(find.textContaining('Não foi possível seguir agora'),
          findsOneWidget);
      expect(_inDock('Seguir'), findsOneWidget);
    });
  });

  testWidgets('compartilhar manda o nome e o link do perfil', (tester) async {
    final shared = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _shareChannel,
      (call) async {
        shared.add((call.arguments as Map)['text'] as String);
        return 'dev.fluttercommunity.plus/share/unavailable';
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(_shareChannel, null),
    );
    start(tester);
    await page.open();
    await tester.tap(find.byTooltip('Compartilhar'));
    await page.settle(300);
    expect(
      shared.single,
      contains(
        'Confira o perfil de Rafa no NexaGO. '
        '${athletePublicProfileUrl(testProfile())}',
      ),
    );
  });

  testWidgets('Voltar sai do perfil', (tester) async {
    start(tester);
    await page.open();
    await tester.tap(find.byTooltip('Voltar'));
    await page.settle();
    expect(find.text('lista'), findsOneWidget);
  });

  group('dono do perfil', () {
    testWidgets('Editar no lugar de Seguir, e Compartilhar continua', (
      tester,
    ) async {
      start(tester);
      await page.open(viewerId: testAthleteId);
      expect(find.text('Seguir'), findsNothing);
      expect(find.byTooltip('Compartilhar'), findsOneWidget);
      await tester.tap(_inDock('Editar perfil'));
      await page.settle();
      expect(page.opened, ['${AppRouteNames.athleteProfileEdit}:']);
    });

    testWidgets('a partida abre para o dono e não para a visita', (
      tester,
    ) async {
      start(tester);
      await page.open();
      await page.toggleSheet();
      await page.tapTab('matches');
      await page.tapInSheet(find.text('Dutra / Paiva'));
      expect(page.opened, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      await page.open(viewerId: testAthleteId);
      await page.toggleSheet();
      await page.tapTab('matches');
      await page.tapInSheet(find.text('Dutra / Paiva'));
      expect(
        page.opened,
        ['${AppRouteNames.athleteMatchDetail}:open-final'],
      );
    });

    testWidgets('o próprio perfil privado segue aberto', (tester) async {
      start(tester);
      await page.open(
        viewerId: testAthleteId,
        profile: testProfile(privacy: _private()),
      );
      expect(_inDock('Editar perfil'), findsOneWidget);
    });
  });

  group('visto pelo professor', () {
    testWidgets('faixa no lugar das ações, resumo, avaliar e Torneios', (
      tester,
    ) async {
      start(tester);
      await page.open(professorView: true);
      expect(
        find.descendant(
          of: _dock,
          matching: find.byKey(const Key('public-profile-professor-banner')),
        ),
        findsOneWidget,
      );
      expect(_inDock('Perfil público · Visto como professor'), findsOneWidget);
      expect(find.text('Seguir'), findsNothing);
      expect(find.text('Editar perfil'), findsNothing);
      expect(find.byTooltip('Compartilhar'), findsNothing);

      await page.toggleSheet();
      await page.tapInSheet(find.text('Avaliar aluno'));
      expect(page.opened, ['avaliar']);

      await page.tapTab('tournaments');
      expect(find.text('Open de Verão Guaíba'), findsOneWidget);
    });

    testWidgets('duplas ocultas avisam só o professor', (tester) async {
      final profile = testProfile(
        privacy: const AthletePrivacyPreferences(
          showOthers: AthletePrivacyShowOthers(frequentPartners: false),
        ),
      );
      final hidden = find.byKey(const Key('public-profile-partners-hidden'));
      start(tester);
      await page.open(professorView: true, profile: profile);
      expect(hidden, findsOneWidget);
      expect(find.text('Parceiros frequentes ocultos pelo atleta.'),
          findsOneWidget);
      expect(find.text('Bruno Lacerda'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await page.open(profile: profile);
      expect(hidden, findsNothing);
      expect(find.text('Bruno Lacerda'), findsOneWidget);
    });
  });

  group('perfil privado', () {
    testWidgets('a visita vê só o aviso, com Voltar', (tester) async {
      start(tester);
      await page.open(profile: testProfile(privacy: _private()));
      expect(find.text('Este perfil é privado.'), findsOneWidget);
      expect(find.text('Rafa'), findsNothing);
      expect(_tabBar, findsNothing);
      await tester.tap(find.byTooltip('Voltar'));
      await page.settle();
      expect(find.text('lista'), findsOneWidget);
    });

    testWidgets('o professor vê a tela restrita', (tester) async {
      start(tester);
      await page.open(
        profile: testProfile(privacy: _private()),
        professorView: true,
      );
      expect(
        find.byKey(const Key('public-profile-restricted')),
        findsOneWidget,
      );
      expect(find.text('#12'), findsNothing);
    });
  });

  group('ranking e elo', () {
    testWidgets('sem ranking e com o elo desligado, nada no lugar', (
      tester,
    ) async {
      start(tester);
      await page.open(
        ranking: const AthletePublicRankingSnapshot(),
        hasElo: false,
      );
      expect(find.text('Ranking BR'), findsNothing);
      expect(find.textContaining('Elo '), findsNothing);
      expect(find.byTooltip('Elo Desafiante II'), findsNothing);
    });

    testWidgets('com os dois, número, pílula e emblema', (tester) async {
      start(tester);
      await page.open();
      expect(find.bySemanticsLabel('Ranking BR: 12º'), findsOneWidget);
      expect(find.text('Elo Desafiante II'), findsOneWidget);
      expect(find.byTooltip('Elo Desafiante II'), findsOneWidget);
    });

    testWidgets('a pílula do elo não encosta no rótulo do ranking', (
      tester,
    ) async {
      for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (390.0, 2.0)]) {
        start(tester, size: Size(width, 640), textScale: scale);
        await tester.pumpWidget(const SizedBox.shrink());
        await page.open();
        final pill = tester.getRect(find.text('Elo Desafiante II'));
        final label = tester.getRect(find.text('Ranking BR').first);
        expect(pill.right, lessThan(label.left), reason: '$width × $scale');
      }
    });

    testWidgets('ouro, prata e bronze só no pódio', (tester) async {
      start(tester);
      final colors = <int, Color>{};
      for (final rank in [1, 2, 3, 4, 5]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await page.open(ranking: AthletePublicRankingSnapshot(rank: rank));
        colors[rank] = tester
            .widget<Text>(
              find.byWidgetPredicate(
                (w) =>
                    w is Text && w.semanticsLabel == 'Ranking BR: $rankº',
              ),
            )
            .style!
            .color!;
      }
      expect(colors.values.toSet(), hasLength(4));
      expect(colors[4], colors[5]);
    });
  });

  group('o que o perfil abre', () {
    testWidgets('dupla, pódio e destaque', (tester) async {
      start(tester);
      await page.open();
      await page.toggleSheet();
      await page.tapInSheet(find.text('Bruno Lacerda'));
      expect(page.opened.last, '${AppRouteNames.athleteProfile}:bruno');
      await tester.pageBack();
      await page.settle();

      await page.tapTab('achievements');
      await page.tapInSheet(find.text('Copa Litoral Norte'));
      expect(
        page.opened.last,
        '${AppRouteNames.tournamentDetail}:Copa Litoral Norte',
      );
      await tester.pageBack();
      await page.settle();

      await page.tapInSheet(find.text('Melhor bloqueio'));
      expect(
        page.opened.last,
        '${AppRouteNames.tournamentVoting}:gaucho/avancado',
      );
    });

    testWidgets('pelada e "Ver todas"', (tester) async {
      start(tester);
      await page.open();
      await page.toggleSheet();
      await page.tapTab('peladas');
      await page.tapInSheet(find.byKey(const Key('pelada-row-p2')));
      expect(page.opened.last, 'pelada:p2');
      await tester.pageBack();
      await page.settle();
      await page.tapInSheet(find.byKey(const Key('public-profile-peladas-all')));
      expect(page.opened.last, 'peladas:$testAthleteId');
    });

    testWidgets('sem id não abre nada', (tester) async {
      start(tester);
      await page.open(
        podiums: const [
          AthletePodium(
            tournamentId: ' ',
            tournamentName: 'Copa sem id',
            place: 1,
            year: 2026,
          ),
        ],
        awards: const [
          VotingAward(
            id: 'x',
            uid: testAthleteId,
            tournamentId: '',
            tournamentName: 'Copa',
            categoryId: '',
            categoryName: '',
            awardLabel: 'Melhor saque',
          ),
        ],
      );
      await page.toggleSheet();
      await page.tapTab('achievements');
      await page.tapInSheet(find.text('Copa sem id'));
      await page.tapInSheet(find.text('Melhor saque'));
      expect(page.opened, isEmpty);
    });
  });

  testWidgets('alvos de toque de 44 e nomes para o leitor de tela', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    start(tester);
    await page.open();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await page.toggleSheet();
    for (final tab in ['overview', 'matches', 'peladas', 'achievements']) {
      await page.tapTab(tab);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }
    semantics.dispose();
  });

  group('sem estouro', () {
    for (final (label, size, scale) in [
      ('320 de largura', const Size(320, 568), 1.0),
      ('320 com fonte do sistema a 200%', const Size(320, 568), 2.0),
      ('fonte do sistema a 200%', const Size(390, 844), 2.0),
      ('deitado', const Size(844, 390), 1.0),
      ('tablet', const Size(1024, 1366), 1.0),
    ]) {
      testWidgets(label, (tester) async {
        start(tester, size: size, textScale: scale);
        await page.open(
          profile: testProfile(
            name: 'Maria Fernanda de Albuquerque Cavalcanti',
            nickname: null,
          ),
          isFollowing: true,
        );
        expect(tester.takeException(), isNull);
        await page.toggleSheet();
        for (final tab in ['overview', 'matches', 'peladas', 'achievements']) {
          await page.tapTab(tab);
          expect(tester.takeException(), isNull, reason: tab);
        }
      });
    }

    testWidgets('no tablet o conteúdo fica na largura de leitura', (
      tester,
    ) async {
      start(tester, size: const Size(1024, 1366));
      await page.open();
      expect(tester.getSize(_tabBar).width, lessThanOrEqualTo(720));
      expect(tester.getCenter(_tabBar).dx, 512);
      expect(
        tester.getSize(_inDock('Seguir')).width,
        lessThanOrEqualTo(720),
      );
    });
  });
}
