import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_profile_insights.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_public_profile_models.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_body.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_cover.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_cover_framing.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/team_profile/widgets/team_profile_stage.dart';

import 'team_profile_test_support.dart';

const _shareKey = Key('team-profile-share');

Finder _coverArt(String asset) => find.byWidgetPredicate(
  (widget) =>
      widget is Image &&
      widget.image is AssetImage &&
      (widget.image as AssetImage).assetName == asset,
  description: 'Image.asset("$asset")',
);

TeamPublicProfile _duoOf(String? sportCode) => testTeam(
  athletes: [
    testAthlete('caio', 'Caio Monteiro', sportCode: sportCode),
    testAthlete('renan', 'Renan Diniz', sportCode: sportCode),
  ],
);

void main() {
  setUpAll(setUpTeamProfileTests);

  /// O alto da folha, medido pelo puxador.
  double handleTop(WidgetTester tester) =>
      tester.getTopLeft(find.bySemanticsLabel(RegExp(' detalhes'))).dy;

  group('folha', () {
    testWidgets('abre em repouso, com a capa aparecendo', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());

      expect(page.sheet.progress, 0);
      expect(handleTop(tester), closeTo(844 / 2, 40));
      expect(find.bySemanticsLabel('Expandir detalhes'), findsOneWidget);
      expect(find.text('74%'), findsOneWidget);
    });

    testWidgets('arrastar o conteúdo expande e, na volta, recolhe', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());
      final rest = handleTop(tester);

      await tester.dragFrom(const Offset(195, 650), const Offset(0, -160));
      await page.settle();
      expect(page.sheet.progress, 1);
      expect(handleTop(tester), lessThan(rest - 250));
      expect(find.bySemanticsLabel('Recolher detalhes'), findsOneWidget);

      await tester.dragFrom(const Offset(195, 400), const Offset(0, 200));
      await page.settle();
      expect(page.sheet.progress, 0);
    });

    testWidgets('arrasto curto volta; o mesmo curto com impulso expande', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());

      await tester.timedDragFrom(
        const Offset(195, 650),
        const Offset(0, -60),
        const Duration(seconds: 1),
      );
      await page.settle();
      expect(page.sheet.progress, 0);

      await tester.flingFrom(
        const Offset(195, 650),
        const Offset(0, -60),
        1400,
      );
      await page.settle();
      expect(page.sheet.progress, 1);
    });

    testWidgets('um gesto só sobe a folha e segue rolando a lista', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());

      await tester.dragFrom(const Offset(195, 720), const Offset(0, -480));
      await tester.pump();
      expect(page.sheet.progress, 1);
      expect(page.sheet.contentOffset, greaterThan(60));
    });

    testWidgets('capa, puxador e abas também arrastam a folha', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());

      for (final from in [
        const Offset(195, 300),
        const Offset(195, 434),
        const Offset(195, 470),
      ]) {
        await tester.dragFrom(from, const Offset(0, -150));
        await page.settle();
        expect(page.sheet.progress, 1, reason: 'arrasto a partir de $from');
        await page.expand();
        expect(page.sheet.progress, 0);
      }
    });

    testWidgets('tocar no puxador alterna, com vibração no encaixe', (
      tester,
    ) async {
      final haptics = <String?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String?);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());

      await tester.tap(find.bySemanticsLabel('Expandir detalhes'));
      await page.settle();
      expect(page.sheet.progress, 1);
      expect(haptics, ['HapticFeedbackType.selectionClick']);

      await tester.tap(find.bySemanticsLabel('Recolher detalhes'));
      await page.settle();
      expect(page.sheet.progress, 0);
      expect(haptics, hasLength(2));
    });

    testWidgets('girar o aparelho mantém a folha expandida', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());
      await page.expand();

      tester.view.physicalSize = const Size(844, 390);
      await page.settle();
      expect(tester.takeException(), isNull);
      expect(page.sheet.progress, 1);
    });

    testWidgets('puxar para baixo em repouso busca tudo de novo', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());
      expect(page.profileLoads, 1);

      await tester.dragFrom(const Offset(195, 600), const Offset(0, 40));
      await page.settle();
      expect(page.profileLoads, 1, reason: 'puxada curta não atualiza');

      await tester.dragFrom(const Offset(195, 600), const Offset(0, 220));
      await page.settle();
      expect(page.profileLoads, 2);
      expect(page.sheet.progress, 0);
    });
  });

  group('movimento reduzido', () {
    testWidgets('a folha troca de lugar no mesmo quadro', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(
        profile: duoProfile(),
        history: duoHistory(),
        reduceMotion: true,
      );

      await tester.tap(find.bySemanticsLabel('Expandir detalhes'));
      await tester.pump();
      expect(page.sheet.progress, 1);

      await tester.tap(find.bySemanticsLabel('Recolher detalhes'));
      await tester.pump();
      expect(page.sheet.progress, 0);

      await tester.dragFrom(const Offset(195, 650), const Offset(0, -160));
      await tester.pump();
      await tester.pump();
      expect(page.sheet.progress, 1);
    });

    testWidgets('a capa não anda com a folha no meio do curso', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(
        profile: duoProfile(),
        history: duoHistory(),
        reduceMotion: true,
      );
      Rect photo() => tester.getRect(find.byType(TeamProfileCoverImage).first);

      final atRest = photo();
      page.sheet.scroll.jumpTo(page.sheet.range * 0.4);
      await tester.pump();
      expect(photo(), atRest);
    });
  });

  group('abas', () {
    testWidgets('tocar numa aba troca o conteúdo e sobe a folha', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());

      await page.tapTab('Histórico');
      expect(page.sheet.progress, 1);
      expect(find.text('Até onde chegou'), findsOneWidget);
      expect(find.text('3 títulos em 7 torneios'), findsOneWidget);

      await page.tapTab('Confrontos');
      expect(find.text('Saldo contra 6 adversários'), findsOneWidget);
      expect(find.text('Até onde chegou'), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Confrontos')),
        isSemantics(isSelected: true),
      );
    });

    testWidgets('deslizar de lado troca; no começo e curto, não', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());
      Future<void> swipe(double dx) async {
        await tester.timedDragFrom(
          const Offset(195, 700),
          Offset(dx, 0),
          const Duration(seconds: 1),
        );
        await page.settle();
      }

      await swipe(150);
      expect(find.text('Fase atual'), findsOneWidget);
      await swipe(-50);
      expect(find.text('Fase atual'), findsOneWidget);

      await swipe(-150);
      expect(find.text('Até onde chegou'), findsOneWidget);
      await swipe(-150);
      expect(find.text('Saldo contra 6 adversários'), findsOneWidget);
      await swipe(150);
      expect(find.text('Até onde chegou'), findsOneWidget);
    });

    testWidgets('"Ver as 7" leva ao histórico, do começo', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());
      await page.expand();
      await tester.dragFrom(const Offset(195, 600), const Offset(0, -250));
      await page.settle();

      await tester.tap(find.bySemanticsLabel('Ver as 7 campanhas'));
      await page.settle();
      expect(find.text('Até onde chegou'), findsOneWidget);
      expect(page.sheet.contentOffset, 0);
      expect(page.sheet.progress, 1);
    });
  });

  group('doca', () {
    testWidgets('visitante segue e deixa de seguir na hora', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());
      expect(find.text('Sua equipe'), findsNothing);
      expect(find.byKey(_shareKey), findsOneWidget);

      await tester.tap(find.text('Seguir'));
      await tester.pump();
      expect(find.text('Seguindo'), findsOneWidget);
      await page.settle();
      expect(page.follow.calls, [true]);

      await tester.tap(find.text('Seguindo'));
      await page.settle();
      expect(find.text('Seguir'), findsOneWidget);
      expect(page.follow.calls, [true, false]);
    });

    testWidgets('sem rede, o botão volta para "Seguir"', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());
      page.follow.fails = true;

      await tester.tap(find.text('Seguir'));
      await page.settle();
      expect(find.text('Seguir'), findsOneWidget);
    });

    testWidgets('quem já segue vê "Seguindo"', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), isFollowing: true);
      expect(find.text('Seguindo'), findsOneWidget);
    });

    testWidgets('a própria equipe compartilha e não tem "Seguir"', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: squadProfile(), history: squadHistory());
      expect(find.text('Sua equipe'), findsOneWidget);
      expect(find.text('Compartilhar'), findsOneWidget);
      expect(find.byKey(_shareKey), findsOneWidget);
      expect(find.text('Seguir'), findsNothing);
    });

    testWidgets('à procura de parceiro não há o que compartilhar', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(
        profile: testTeam(
          athletes: [testAthlete('caio', 'Caio Monteiro')],
          lookingForPartner: true,
          isMine: true,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(_shareKey), findsNothing);
      expect(find.text('Sua equipe'), findsOneWidget);
    });
  });

  group('capa', () {
    testWidgets('dupla de vôlei de praia: o atleta passa na frente do nome', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());

      expect(find.byType(TeamProfileCoverCutout), findsOneWidget);
      // O recorte coincide com a foto: mesma caixa, mesma transformação.
      expect(
        tester.getRect(find.byType(TeamProfileCoverCutout)),
        tester.getRect(find.byType(TeamProfileCoverImage).first),
      );
      // Pintado depois do nome.
      final order = tester
          .widgetList(
            find.descendant(
              of: find.byType(TeamProfileStage),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is TeamProfileCoverCutout ||
                    (w is Text && w.data == 'Caio/Renan'),
              ),
            ),
          )
          .toList();
      expect(order.first, isA<Text>());
      expect(order.last, isA<TeamProfileCoverCutout>());
    });

    testWidgets('arte sem contorno conhecido: nome inteiro, sem recorte', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: _duoOf('BEACH_TENNIS'));

      expect(
        _coverArt('assets/images/team_covers/beach_tennis_dupla.webp'),
        findsOneWidget,
      );
      expect(find.byType(TeamProfileCoverCutout), findsNothing);
    });

    testWidgets('nome longo quebra na barra e fica inteiro na frente', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(name: 'Maria Fernanda/Ana Carolina'));
      expect(find.text('Maria Fernanda/\nAna Carolina'), findsOneWidget);
      expect(find.byType(TeamProfileCoverCutout), findsNothing);
    });

    testWidgets('quarteto recebe a arte de quarteto', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: squadProfile());
      expect(
        _coverArt('assets/images/team_covers/volei_praia_quarteto.webp'),
        findsWidgets,
      );
      expect(
        _coverArt('assets/images/team_covers/volei_praia_dupla.webp'),
        findsNothing,
      );
    });

    testWidgets('esporte sem arte mantém o fundo pintado', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: _duoOf(null));
      expect(find.byType(TeamProfilePaintedCover), findsOneWidget);
      expect(find.byType(TeamProfileCoverImage), findsNothing);
    });

    test('todo contorno cadastrado cabe na foto', () {
      expect(TeamCoverFraming.assetsWithCutout, hasLength(2));
      for (final asset in TeamCoverFraming.assetsWithCutout) {
        for (final outline in TeamCoverFraming.of(asset).cutouts) {
          for (final point in outline) {
            expect(point.dx, inInclusiveRange(0, 1), reason: asset);
            expect(point.dy, inInclusiveRange(0, 1), reason: asset);
          }
        }
      }
    });
  });

  group('estados', () {
    testWidgets('histórico carregando: o resto já aparece', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      final pending = Completer<TeamMatchHistoryBundle>();
      await page.open(profile: duoProfile(), loadHistory: () => pending.future);
      expect(find.text('Caio Monteiro'), findsOneWidget);
      expect(find.text('1.840'), findsOneWidget);
      expect(find.text('0'), findsNothing, reason: 'zero seria mentira');
      expect(find.bySemanticsLabel('jogos: carregando'), findsOneWidget);

      pending.complete(duoHistory());
      await page.settle();
      expect(find.text('74%'), findsOneWidget);
    });

    testWidgets('histórico falhou: avisa sem derrubar o perfil', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(
        profile: duoProfile(),
        loadHistory: () async => throw Exception('sem rede'),
      );
      expect(find.text('Renan Diniz'), findsOneWidget);
      expect(
        find.textContaining('Não foi possível carregar o histórico'),
        findsOneWidget,
      );
    });

    testWidgets('sem ranking, sem jogos: textos de vazio nas três abas', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(rank: null));
      expect(find.textContaining('Ainda sem'), findsOneWidget);
      expect(find.text('Nenhuma campanha registrada ainda.'), findsOneWidget);
      expect(find.text('Fase atual'), findsNothing);
      await page.tapTab('Histórico');
      expect(find.text('Histórico vazio por enquanto.'), findsOneWidget);
      await page.tapTab('Confrontos');
      expect(find.text('Ainda não há confrontos registrados.'), findsOneWidget);
    });

    testWidgets('tocar na linha abre o perfil do atleta', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile(), history: duoHistory());
      await page.expand();
      await tester.tap(find.text('Renan Diniz'));
      await page.settle();
      expect(page.openedAthletes, ['renan']);
    });

    testWidgets('linha do atleta fala idade, capitão e ranking', (
      tester,
    ) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: squadProfile(), history: squadHistory());
      expect(
        find.bySemanticsLabel(
          'Abrir perfil de Diego Farias, Adulto, capitão, '
          'ranking individual #12',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Voltar sai da tela', (tester) async {
      useTeamProfileScreen(tester);
      final page = TeamProfileHarness(tester);
      await page.open(profile: duoProfile());
      await tester.tap(find.byTooltip('Voltar'));
      await page.settle();
      expect(find.byType(TeamProfileBody), findsNothing);
      expect(find.text('lista'), findsOneWidget);
    });
  });

  group('não estoura', () {
    for (final (name, size, scale) in [
      ('tela de 320', const Size(320, 568), 1.0),
      ('fonte do sistema em 200%', const Size(360, 740), 2.0),
      ('deitado', const Size(844, 390), 1.0),
      ('tablet', const Size(1024, 1366), 1.0),
    ]) {
      testWidgets(name, (tester) async {
        useTeamProfileScreen(tester, size: size, textScale: scale);
        final page = TeamProfileHarness(tester);
        await page.open(profile: squadProfile(), history: squadHistory());
        await page.expand();
        for (final tab in ['Histórico', 'Confrontos', 'Visão geral']) {
          await page.tapTab(tab);
          expect(tester.takeException(), isNull, reason: tab);
        }
      });
    }
  });

  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('tons de texto da folha passam de 4,5:1 no $name', (
      tester,
    ) async {
      late TeamProfilePalette palette;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              palette = TeamProfilePalette.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      void check(String what, Color ink, Color ground) => expect(
        _contrast(ink, ground, palette.sheet),
        greaterThanOrEqualTo(4.5),
        reason: what,
      );
      final sheet = palette.sheet;
      check('texto', palette.ink, sheet);
      check('apoio', palette.muted, sheet);
      check('campanha', palette.softInk, sheet);
      check('destaque', palette.accent, sheet);
      check('destaque na pílula', palette.accent, palette.quiet);
      check('vitória', palette.win, sheet);
      check('derrota', palette.loss, sheet);
      for (final stage in TeamCampaignStage.values) {
        check('resultado ${stage.name}', palette.stage(stage), sheet);
      }
      check('aba', palette.tabInk, palette.track);
      check('aba ativa', palette.ink, palette.thumb);
      for (final won in [true, false]) {
        for (final isLast in [true, false]) {
          final tone = palette.result(won: won, isLast: isLast);
          check('jogo $won/$isLast', tone.ink, tone.fill);
        }
      }
      for (var i = 0; i < 4; i++) {
        final tone = palette.initials(i);
        check('iniciais $i', tone.ink, tone.fill);
      }
    });
  }
}

/// Contraste de [ink] sobre [ground], que pode ser translúcido sobre [sheet].
double _contrast(Color ink, Color ground, Color sheet) {
  final base = Color.alphaBlend(ground, sheet);
  final a = Color.alphaBlend(ink, base).computeLuminance();
  final b = base.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}
