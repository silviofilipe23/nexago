// A página do detalhe inteira, com tudo o que ela lê trocado por dados locais.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_live_stream.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_list_status_pill.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/live_stream/tournament_live_stream_section.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_action_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_list.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_cover.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_facts_block.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_info_group.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_link_row.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_podium_section.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_prizes_section.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_teams_strip.dart';

import 'before_poster_support.dart' show envName, loadPosterFonts, posterEnvs;
import 'tournament_detail_page_scenarios.dart';
import 'tournament_detail_page_support.dart';
import 'tournament_poster_test_support.dart';

/// Tela alta: a rolagem inteira fica montada.
const _tall = Size(390, 3000);

Finder _inBar(String text) => find.descendant(
  of: find.byType(PosterActionBar),
  matching: find.text(text),
);

Finder _inInfo(String text) => find.descendant(
  of: find.byType(PosterInfoGroup),
  matching: find.text(text),
);

Finder _inCard(String text) => find.descendant(
  of: find.byType(PosterCategoryCard),
  matching: find.text(text),
);

Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(BottomSheet), matching: finder);

/// Todo o texto na tela, de cima para baixo.
String _screenText(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    text.data ?? text.textSpan?.toPlainText() ?? '',
].join('\n');

/// Confere que os textos aparecem de cima para baixo nesta ordem.
void _expectOrder(WidgetTester tester, List<Finder> finders) {
  final tops = [for (final f in finders) tester.getTopLeft(f.first).dy];
  expect(tops, [...tops]..sort(), reason: 'seções fora de ordem: $tops');
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await loadPosterFonts();
  });

  group('antes do evento', () {
    testWidgets('visitante vê nome, vagas, categorias, preço e a ação', (
      tester,
    ) async {
      await pumpDetailPage(tester, upcomingPage(), size: _tall);

      expect(find.text('Open de Verão'), findsOneWidget);
      expect(find.text('32 vagas restantes'), findsOneWidget);
      expect(_inCard('Feminino Iniciante'), findsOneWidget);
      expect(_inCard('Misto Livre'), findsOneWidget);
      expect(_inCard(r'R$ 120'), findsOneWidget);
      expect(_inCard('por dupla'), findsNWidgets(2));
      expect(_inBar('Inscrever minha dupla'), findsOneWidget);
      expect(_inBar(r'R$ 120'), findsOneWidget);
    });

    testWidgets('as seções seguem a ordem combinada', (tester) async {
      await pumpDetailPage(tester, upcomingPage(), size: _tall);

      _expectOrder(tester, [
        find.byType(PosterCover),
        find.byType(PosterFactsBlock),
        find.text('32 vagas restantes'),
        find.text('Categorias'),
        find.text('Quem já está dentro'),
        find.byType(PosterPrizesSection),
        find.byType(PosterInfoGroup),
        find.textContaining('Grupos, jogos e palpites aparecem aqui'),
      ]);
    });

    testWidgets('marcar a categoria troca a barra; tocar de novo desfaz', (
      tester,
    ) async {
      await pumpDetailPage(tester, upcomingPage(), size: _tall);

      await tapOn(tester, _inCard('Feminino Iniciante'));
      expect(_inBar('Feminino Iniciante'), findsOneWidget);
      expect(_inBar('Inscrever'), findsOneWidget);

      await tapOn(tester, _inCard('Feminino Iniciante'));
      expect(_inBar('Inscrever minha dupla'), findsOneWidget);
    });

    testWidgets('inscrever leva a categoria marcada', (tester) async {
      final page = await pumpDetailPage(tester, upcomingPage(), size: _tall);

      await tapOn(tester, _inCard('Feminino Iniciante'));
      await tester.tap(_inBar('Inscrever'));
      await settle(tester);

      expect(locationOf(page), '/torneios/t1/inscricao');
      expect(queryOf(page), {'categoryId': 'fem'});
    });

    testWidgets('sem marcar, inscrever pergunta em qual categoria', (
      tester,
    ) async {
      final page = await pumpDetailPage(tester, upcomingPage());

      await tester.tap(_inBar('Inscrever minha dupla'));
      await settle(tester);
      expect(locationOf(page), '/torneios/t1');
      expect(find.text('Em qual categoria?'), findsOneWidget);
      expect(_inSheet(find.textContaining('Inscrever')), findsNothing);

      await tester.tap(_inSheet(find.text('Misto Livre')));
      await settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(_inBar('Misto Livre'), findsOneWidget);

      await tester.tap(_inBar('Inscrever'));
      await settle(tester);
      expect(locationOf(page), '/torneios/t1/inscricao');
      expect(queryOf(page), {'categoryId': 'mix'});
    });

    testWidgets('só uma em que dá para entrar: inscreve direto nela', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        PageData(
          tournament: pageTournament(
            posterTournament(
              offers: [
                posterOffer(id: 'masc', name: 'Masculino', gender: 'male'),
                posterOffer(),
              ],
            ),
          ),
          profile: posterProfile(),
        ),
      );

      await tester.tap(_inBar('Inscrever minha dupla'));
      await settle(tester);

      expect(locationOf(page), '/torneios/t1/inscricao');
      expect(queryOf(page), {'categoryId': 'fem'});
    });

    testWidgets('só dá para entrar na fila: mostra a folha antes', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        PageData(
          tournament: pageTournament(
            posterTournament(
              offers: [
                posterOffer(id: 'masc', name: 'Masculino', gender: 'male'),
                posterOffer(),
              ],
            ),
          ),
          enrollment: const {'fem': 16},
          profile: posterProfile(),
        ),
      );

      await tester.tap(_inBar('Inscrever minha dupla'));
      await settle(tester);

      expect(locationOf(page), '/torneios/t1');
      expect(_inSheet(find.text('Fila de espera')), findsOneWidget);
    });

    testWidgets('sem categoria cadastrada, o assistente resolve', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        PageData(
          tournament: pageTournament(
            posterTournament(offers: const [], spotsTotal: 16, spotsLeft: 8),
          ),
        ),
      );

      await tester.tap(_inBar('Inscrever minha dupla'));
      await settle(tester);

      expect(locationOf(page), '/torneios/t1/inscricao');
      expect(queryOf(page), isEmpty);
    });

    testWidgets('a folha da categoria escolhe; quem inscreve é a barra', (
      tester,
    ) async {
      final page = await pumpDetailPage(tester, upcomingPage(), size: _tall);

      await tapOn(tester, find.text('Prêmios, grupos e jogos').first);
      await tester.tap(find.text('Escolher esta categoria'));
      await settle(tester);

      expect(locationOf(page), '/torneios/t1');
      expect(_inBar('Feminino Iniciante'), findsOneWidget);
      await tester.tap(_inBar('Inscrever'));
      await settle(tester);
      expect(queryOf(page), {'categoryId': 'fem'});
    });

    testWidgets('pagamento pendente continua a inscrição da categoria', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        upcomingPage(registrations: unpaidFem),
      );

      await tester.tap(_inBar('Continuar inscrição'));
      await settle(tester);

      expect(locationOf(page), '/torneios/t1/inscricao');
      expect(queryOf(page), {'categoryId': 'fem'});
    });

    testWidgets('inscrição paga some com a barra e leva à Minha inscrição', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        upcomingPage(registrations: paidFem),
        size: _tall,
      );

      expect(tester.getSize(find.byType(PosterActionBar)).height, 0);
      expect(find.text('32 vagas restantes'), findsNothing);
      await tapOn(tester, find.text('Inscrição confirmada'));
      expect(locationOf(page), '/torneios/t1/minha-inscricao');
    });

    testWidgets('quem já está dentro abre a dupla', (tester) async {
      final page = await pumpDetailPage(tester, upcomingPage(), size: _tall);

      await tapOn(tester, find.text('Bia e Lu'));

      expect(locationOf(page), '/competir/duplas/team-1');
    });
  });

  group('capa sem foto enviada', () {
    List<String> coverAssets(WidgetTester tester) => [
      for (final image in tester.widgetList<Image>(
        find.descendant(
          of: find.byType(PosterCover),
          matching: find.byType(Image),
        ),
      ))
        if (image.image case final AssetImage asset) asset.assetName,
    ];

    testWidgets('usa a arte do esporte, com o selo legível sobre a foto', (
      tester,
    ) async {
      await pumpDetailPage(tester, upcomingPage());

      expect(coverAssets(tester), ['assets/images/sports/volei_praia.webp']);
      final pill = tester.widget<SpotlightListStatusPill>(
        find.descendant(
          of: find.byType(PosterCover),
          matching: find.byType(SpotlightListStatusPill),
        ),
      );
      expect(pill.onPhoto, isTrue);
    });

    testWidgets('torneio sem esporte não quebra nem inventa arte', (
      tester,
    ) async {
      await pumpDetailPage(
        tester,
        upcomingPage(tournament: scenarioTournament(sport: '')),
      );

      expect(tester.takeException(), isNull);
      expect(coverAssets(tester), isEmpty);
      expect(find.text('Open de Verão'), findsOneWidget);
    });
  });

  group('abertura agendada', () {
    PageData scheduled(DateTime opensAt) =>
        upcomingPage(tournament: scenarioTournament(opensAt: opensAt));

    testWidgets('antes da hora não há ação', (tester) async {
      await pumpDetailPage(
        tester,
        scheduled(posterNow.add(const Duration(hours: 1))),
      );

      expect(tester.getSize(find.byType(PosterActionBar)).height, 0);
      expect(find.text('Inscrições abertas'), findsNothing);
    });

    testWidgets('quem está parado na tela vê a inscrição abrir sozinha', (
      tester,
    ) async {
      final opensAt = posterNow.add(const Duration(minutes: 1));
      final data = scheduled(opensAt);
      await pumpDetailPage(tester, data);
      expect(_inBar('Inscrever minha dupla'), findsNothing);

      data.now = opensAt.add(const Duration(seconds: 1));
      await tester.pump(const Duration(minutes: 1));
      await settle(tester);

      expect(_inBar('Inscrever minha dupla'), findsOneWidget);
    });
  });

  group('barreira de acesso', () {
    Future<PageHarness> tapRegister(
      WidgetTester tester,
      TournamentAccessState access,
    ) async {
      final page = await pumpDetailPage(
        tester,
        PageData(
          tournament: scenarioTournament(),
          profile: posterProfile(),
          access: access,
        ),
      );
      await tapOn(tester, _inCard('Feminino Iniciante'));
      await tester.tap(_inBar('Inscrever'));
      await settle(tester);
      return page;
    }

    testWidgets('perfil incompleto vai completar o perfil', (tester) async {
      final page = await tapRegister(
        tester,
        const TournamentAccessState(
          canAccess: false,
          onboardingCompleted: true,
          isProfileComplete: false,
          blockMessage: 'Complete seu perfil para competir.',
        ),
      );

      expect(locationOf(page), AppRoutes.athleteCompleteProfile);
      expect(find.text('Complete seu perfil para competir.'), findsOneWidget);
    });

    testWidgets('sem cadastro inicial vai para o começo dele', (tester) async {
      final page = await tapRegister(tester, TournamentAccessState.locked);

      expect(locationOf(page), AppRoutes.athleteOnboardingWelcome);
    });
  });

  group('dia do jogo', () {
    testWidgets('mostra o ingresso com o horário e entra no Modo Focus', (
      tester,
    ) async {
      final page = await pumpDetailPage(tester, gameDayPage(), size: _tall);

      expect(find.text('15:40'), findsOneWidget);
      expect(find.text('em 30 min'), findsOneWidget);
      expect(find.byType(PosterCover), findsNothing);

      await tester.tap(_inBar('Entrar no Modo Focus'));
      await settle(tester);
      expect(locationOf(page), '/torneios/t1/focus');
    });

    testWidgets('as seções seguem a ordem combinada', (tester) async {
      await pumpDetailPage(tester, gameDayPage(), size: _tall);

      _expectOrder(tester, [
        find.text('15:40'),
        find.text('Ao vivo agora'),
        find.text('Palpites abertos'),
        find.byKey(const Key('tournament-voting-card')),
        find.text('Categorias'),
        find.byType(PosterInfoGroup),
      ]);
      expect(_inInfo('Sua inscrição'), findsOneWidget);
      expect(
        _inInfo('Inscrição confirmada · Feminino Iniciante'),
        findsOneWidget,
      );
    });

    testWidgets('a contagem anda sozinha', (tester) async {
      final data = gameDayPage();
      await pumpDetailPage(tester, data);
      expect(find.text('em 30 min'), findsOneWidget);

      data.now = posterGameDay.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 30));

      expect(find.text('em 25 min'), findsOneWidget);
    });

    testWidgets('o relógio para quando o evento acaba', (tester) async {
      final updates = StreamController<TournamentDetail?>();
      addTearDown(updates.close);
      final base = gameDayPage();
      final data = PageData(
        tournamentStream: () => updates.stream,
        now: posterGameDay,
        profile: base.profile,
        registrations: base.registrations,
        teamIds: base.teamIds,
        cards: base.cards,
      );
      updates.add(base.tournament);
      await pumpDetailPage(tester, data);
      expect(find.text('em 30 min'), findsOneWidget);

      updates.add(
        scenarioTournament(
          status: TournamentListingStatus.completed,
          raw: 'completed',
        ),
      );
      await settle(tester);

      final reads = data.clockReads;
      await tester.pump(const Duration(seconds: 61));
      expect(data.clockReads, reads);
      expect(find.text('Concluído'), findsOneWidget);
    });

    testWidgets('com live no ar as partidas têm um listener só', (
      tester,
    ) async {
      final data = gameDayPage(
        liveStream: const TournamentLiveStream(videoId: 'abcdefghijk'),
      );
      await pumpDetailPage(tester, data, size: _tall);

      expect(data.cardsReads, 1);
      _expectOrder(tester, [
        find.text('15:40'),
        find.byType(TournamentLiveStreamSection),
        find.text('Ao vivo agora'),
      ]);
    });

    testWidgets('quem não joga vê a capa, os fatos e os jogos ao vivo', (
      tester,
    ) async {
      final page = await pumpDetailPage(tester, runningPage(), size: _tall);

      _expectOrder(tester, [
        find.byType(PosterCover),
        find.byType(PosterFactsBlock),
        find.text('Ao vivo agora'),
        find.text('Palpites abertos'),
        find.text('Categorias'),
        find.byType(PosterInfoGroup),
      ]);
      expect(_inInfo('Sua inscrição'), findsNothing);
      expect(_inBar('Entrar no Modo Focus'), findsNothing);

      await tapOn(tester, find.text('Rafa Lima e Ju Paes'));
      expect(locationOf(page), '/torneios/t1/ao-vivo/m2');
    });

    testWidgets('módulo que some não deixa buraco; o que aparece respira', (
      tester,
    ) async {
      double rowBottom() => tester.getBottomLeft(find.byType(PosterLinkRow)).dy;
      double listTop() => tester.getTopLeft(find.byType(PosterCategoryList)).dy;

      final full = runningPage();
      await pumpDetailPage(
        tester,
        PageData(tournament: full.tournament, now: full.now, cards: full.cards),
        size: _tall,
      );
      expect(listTop() - rowBottom(), AppSpacing.sectionGap);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpDetailPage(tester, full, size: _tall);
      final card = tester.getRect(
        find.byKey(const Key('tournament-voting-card')),
      );
      // O cartão da votação já traz 8 de cada lado.
      expect(card.top + AppSpacing.sm - rowBottom(), AppSpacing.sectionGap);
      expect(card.bottom, lessThan(listTop()));
    });

    testWidgets('palpites abre o ranking da torcida', (tester) async {
      final page = await pumpDetailPage(tester, runningPage(), size: _tall);

      await tapOn(tester, find.text('Palpites abertos'));

      expect(locationOf(page), '/torneios/t1/palpites');
    });
  });

  group('depois do evento', () {
    testWidgets('mostra o pódio e ele abre o pódio completo', (tester) async {
      final page = await pumpDetailPage(tester, finishedPage(), size: _tall);

      expect(find.text('Marina Alves e Bia Rocha'), findsOneWidget);
      await tapOn(tester, find.text('Pódio'));

      expect(locationOf(page), '/torneios/t1/podio');
    });

    testWidgets('sem final decidida não existe pódio', (tester) async {
      await pumpDetailPage(tester, upcomingPage(), size: _tall);
      expect(find.text('Pódio'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpDetailPage(tester, runningPage(), size: _tall);
      expect(find.text('Pódio'), findsNothing);
    });

    testWidgets('as seções seguem a ordem combinada', (tester) async {
      await pumpDetailPage(
        tester,
        finishedPage(
          invite: reviewInvite(TournamentReviewInviteStatus.submitted),
          myReview: const MyTournamentReview(overall: 5, aspects: {}),
          prizeDraw: closedDraw,
          liveStream: liveStreamOn,
        ),
        size: _tall,
      );

      _expectOrder(tester, [
        find.byType(PosterCover),
        find.byType(PosterFactsBlock),
        find.byType(TournamentLiveStreamSection),
        find.text('Pódio'),
        find.text('Você avaliou ★ 5 · Editar'),
        find.text('Sorteio encerrado'),
        find.text('Palpites'),
        find.text('COMO OS ATLETAS AVALIARAM'),
        find.text('Categorias'),
        find.byType(PosterPrizesSection),
        find.byType(PosterInfoGroup),
      ]);
    });

    for (final status in [
      TournamentListingStatus.completed,
      TournamentListingStatus.ended,
    ]) {
      testWidgets('${status.name}: some a taxa, fica o prêmio total', (
        tester,
      ) async {
        await pumpDetailPage(tester, finishedPage(status: status), size: _tall);

        expect(find.text(r'R$ 120'), findsNothing);
        expect(find.text('por dupla'), findsNothing);
        expect(find.textContaining('Inscrever'), findsNothing);
        expect(find.text(r'R$ 1.950'), findsOneWidget);
      });
    }

    testWidgets('convite pendente vira a ação de avaliar', (tester) async {
      final data = finishedPage(
        invite: reviewInvite(TournamentReviewInviteStatus.pending),
      );
      final page = await pumpDetailPage(tester, data);

      await tester.tap(_inBar('Avaliar torneio'));
      await settle(tester);

      expect(locationOf(page), '/torneios/t1/avaliar');
      // A nota só pode ser lida depois do envio.
      expect(data.myReviewReads, 0);
    });

    testWidgets('avaliação enviada mostra a nota e abre a edição', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        finishedPage(
          invite: reviewInvite(TournamentReviewInviteStatus.submitted),
          myReview: const MyTournamentReview(overall: 4, aspects: {}),
        ),
        size: _tall,
      );

      expect(find.text('Dá pra editar até 24/01'), findsOneWidget);
      await tapOn(tester, find.text('Você avaliou ★ 4 · Editar'));

      expect(locationOf(page), '/torneios/t1/avaliar');
    });

    testWidgets('prazo vencido só informa', (tester) async {
      final page = await pumpDetailPage(
        tester,
        finishedPage(
          invite: reviewInvite(
            TournamentReviewInviteStatus.expired,
            closesAt: DateTime(2027, 1, 19, 12),
          ),
        ),
        size: _tall,
      );

      await tapOn(tester, find.text('Avaliação encerrada em 19/01'));

      expect(locationOf(page), '/torneios/t1');
      expect(tester.getSize(find.byType(PosterActionBar)).height, 0);
    });

    testWidgets('sem convite não se fala em avaliar', (tester) async {
      await pumpDetailPage(tester, finishedPage(summary: null), size: _tall);

      for (final text in [
        'Avaliar',
        'Você avaliou',
        'Avaliação encerrada',
        'COMO OS ATLETAS AVALIARAM',
      ]) {
        expect(find.textContaining(text), findsNothing);
      }
      // Sem números públicos a capa também não ganha estrela.
      expect(
        find.descendant(
          of: find.byType(PosterCover),
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsNothing,
      );
      expect(find.textContaining('★'), findsNothing);
    });

    testWidgets('o selo da nota aparece na capa', (tester) async {
      await pumpDetailPage(tester, finishedPage(), size: _tall);

      expect(
        find.descendant(
          of: find.byType(PosterCover),
          matching: find.text('4,6 · 23 avaliações'),
        ),
        findsOneWidget,
      );
    });
  });

  group('entradas que a página antiga já tinha', () {
    testWidgets('1. depois do evento o sorteio encerrado leva ao resultado', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        finishedPage(prizeDraw: closedDraw),
        size: _tall,
      );

      expect(find.text('Sorteio encerrado'), findsOneWidget);
      await tapOn(tester, find.text('Ver resultado'));
      expect(locationOf(page), '/torneios/t1/brindes');
    });

    testWidgets('2. depois do evento os palpites viram ranking', (
      tester,
    ) async {
      final page = await pumpDetailPage(tester, finishedPage(), size: _tall);

      expect(find.text('Palpites abertos'), findsNothing);
      expect(find.text('Veja o ranking da torcida'), findsOneWidget);
      await tapOn(tester, find.text('Palpites'));
      expect(locationOf(page), '/torneios/t1/palpites');
    });

    testWidgets('3. final decidida mostra o pódio com o evento no ar', (
      tester,
    ) async {
      final decided = [decidedMixFinal()];
      for (final data in [
        gameDayPage(extraCards: decided),
        runningPage(extraCards: decided),
      ]) {
        final page = await pumpDetailPage(tester, data, size: _tall);
        _expectOrder(tester, [
          find.text('Ao vivo agora'),
          find.text('Pódio'),
          find.text('Palpites abertos'),
        ]);
        await tapOn(tester, find.text('Tati Melo e Nina Costa').last);
        expect(locationOf(page), '/torneios/t1/podio');
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('4. no dia do jogo a pendência aparece sob o ingresso', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        gameDayPage(registrations: unpaidFem),
        size: _tall,
      );

      final status = find.byType(PosterMyStatusBlock);
      _expectOrder(tester, [
        find.text('15:40'),
        status,
        find.text('Ao vivo agora'),
      ]);
      await tapOn(tester, find.text('Falta pagar a inscrição'));
      expect(locationOf(page), '/torneios/t1/minha-inscricao');

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpDetailPage(tester, gameDayPage(), size: _tall);
      expect(status, findsNothing);
    });

    testWidgets('5. sem a faixa, a linha de inscritos fica antes do evento', (
      tester,
    ) async {
      final withoutStrip = <PageData Function()>[
        () => upcomingPage(signedIn: false),
        () => upcomingPage(teamsStream: () => Stream.value(const [])),
        () => upcomingPage(teamsStream: () => const Stream.empty()),
        () => upcomingPage(teamsStream: () => Stream.error(StateError('x'))),
      ];
      for (final build in withoutStrip) {
        final page = await pumpDetailPage(tester, build(), size: _tall);
        expect(find.byType(PosterTeamsStrip), findsNothing);
        await tapOn(tester, _inInfo('Duplas do torneio'));
        expect(locationOf(page), '/torneios/t1/atletas-inscritos');
        await tester.pumpWidget(const SizedBox.shrink());
      }

      await pumpDetailPage(tester, upcomingPage(), size: _tall);
      expect(find.byType(PosterTeamsStrip), findsOneWidget);
      expect(_inInfo('Duplas do torneio'), findsNothing);
    });

    testWidgets('6. com o evento no ar os prêmios vêm antes do grupo', (
      tester,
    ) async {
      for (final data in [gameDayPage(), runningPage()]) {
        await pumpDetailPage(tester, data, size: _tall);
        _expectOrder(tester, [
          find.text('Categorias'),
          find.byType(PosterPrizesSection),
          find.byType(PosterInfoGroup),
        ]);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('7. depois do evento a transmissão fica sob os fatos', (
      tester,
    ) async {
      final section = find.byType(TournamentLiveStreamSection);
      await pumpDetailPage(
        tester,
        finishedPage(liveStream: liveStreamOn),
        size: _tall,
      );
      _expectOrder(tester, [
        find.byType(PosterFactsBlock),
        section,
        find.text('Pódio'),
      ]);
      expect(tester.getSize(section).height, greaterThan(0));

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpDetailPage(tester, finishedPage(), size: _tall);
      expect(section, findsNothing, reason: 'sem live não ocupa altura');
    });

    testWidgets('sem os módulos opcionais, um respiro só entre seções', (
      tester,
    ) async {
      double gap(Type above, Type below) =>
          tester.getTopLeft(find.byType(below)).dy -
          tester.getBottomLeft(find.byType(above)).dy;

      // Sem live, sorteio, votação nem avaliações públicas.
      await pumpDetailPage(tester, finishedPage(summary: null), size: _tall);
      expect(gap(PosterFactsBlock, PosterPodiumSection), AppSpacing.sectionGap);
      expect(gap(PosterPodiumSection, PosterLinkRow), AppSpacing.sectionGap);
      expect(gap(PosterLinkRow, PosterCategoryList), AppSpacing.sectionGap);
      expect(
        gap(PosterCategoryList, PosterPrizesSection),
        AppSpacing.sectionGap,
      );
      expect(gap(PosterPrizesSection, PosterInfoGroup), AppSpacing.sectionGap);
    });
  });

  group('cancelado', () {
    testWidgets('avisa, não inscreve e mantém o caminho da inscrição', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        cancelledPage(registrations: paidFem),
        size: _tall,
      );

      expect(find.text('Este torneio foi cancelado.'), findsOneWidget);
      expect(find.textContaining('Inscrever'), findsNothing);
      expect(find.text('Categorias'), findsNothing);
      expect(tester.getSize(find.byType(PosterActionBar)).height, 0);

      await tapOn(tester, find.text('Sua inscrição'));
      expect(locationOf(page), '/torneios/t1/minha-inscricao');
    });
  });

  group('equipes inscritas', () {
    testWidgets('com a flag, a faixa antes e a linha depois abrem a lista', (
      tester,
    ) async {
      final before = await pumpDetailPage(tester, upcomingPage(), size: _tall);
      expect(_inInfo('Duplas do torneio'), findsNothing);
      await tapOn(tester, find.text('Quem já está dentro'));
      expect(locationOf(before), '/torneios/t1/atletas-inscritos');

      await tester.pumpWidget(const SizedBox.shrink());
      final after = await pumpDetailPage(tester, finishedPage(), size: _tall);
      await tapOn(tester, _inInfo('Duplas do torneio'));
      expect(locationOf(after), '/torneios/t1/atletas-inscritos');
    });

    testWidgets('sem a flag não há faixa, linha nem leitura', (tester) async {
      final data = upcomingPage(
        tournament: scenarioTournament(enrolledTeamsVisible: false),
      );
      await pumpDetailPage(tester, data, size: _tall);
      expect(find.byType(PosterTeamsStrip), findsNothing);
      expect(data.teamsReads, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpDetailPage(
        tester,
        finishedPage(enrolledTeamsVisible: false),
        size: _tall,
      );
      expect(_inInfo('Duplas do torneio'), findsNothing);
    });

    testWidgets('deslogado, ou com o evento no ar, a lista não é lida', (
      tester,
    ) async {
      final signedOut = upcomingPage(signedIn: false);
      await pumpDetailPage(tester, signedOut, size: _tall);
      expect(signedOut.teamsReads, 0);
      expect(find.byType(PosterTeamsStrip), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      final running = runningPage();
      await pumpDetailPage(tester, running, size: _tall);
      expect(running.teamsReads, 0);
    });
  });

  group('organizador', () {
    PageData withOrganizer({bool public = true, bool scored = true}) =>
        PageData(
          tournament: scenarioTournament(),
          profile: posterProfile(),
          organizerProfile: public ? publicOrganizer : null,
          reputation: scored ? organizerScore : null,
        );

    testWidgets('com perfil público leva a marca, a nota e o toque', (
      tester,
    ) async {
      final page = await pumpDetailPage(tester, withOrganizer(), size: _tall);

      expect(_inInfo('4,7 (86 avaliações em 5 torneios)'), findsOneWidget);
      await tapOn(tester, _inInfo('Areia Viva Eventos'));
      expect(locationOf(page), '/competir/organizadores/org1');
    });

    testWidgets('sem perfil público fica o nome da conta, sem toque', (
      tester,
    ) async {
      final page = await pumpDetailPage(
        tester,
        withOrganizer(public: false),
        size: _tall,
      );

      await tapOn(tester, _inInfo('Ana Organiza'));
      expect(locationOf(page), '/torneios/t1');
    });

    testWidgets('sem reputação a linha não tem estrela', (tester) async {
      await pumpDetailPage(tester, withOrganizer(scored: false), size: _tall);

      expect(_inInfo('Organização'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      expect(find.textContaining('★'), findsNothing);
    });

    testWidgets('torneio sem organizador não consulta perfil', (tester) async {
      final data = PageData(tournament: scenarioTournament(managerId: null));
      await pumpDetailPage(tester, data, size: _tall);

      expect(data.organizerReads, 0);
      expect(_inInfo('Ana Organiza'), findsOneWidget);
    });
  });

  testWidgets('o regulamento abre numa folha', (tester) async {
    await pumpDetailPage(tester, upcomingPage(), size: _tall);

    await tapOn(tester, _inInfo('Regulamento'));

    expect(find.text('Cada dupla joga ao menos dois jogos.'), findsOneWidget);
  });

  group('voltar', () {
    testWidgets('volta para a tela de antes', (tester) async {
      final page = await pumpDetailPage(tester, upcomingPage(), pushed: true);

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await settle(tester);

      expect(locationOf(page), '/origem');
    });

    testWidgets('aberta por link, cai na lista de torneios', (tester) async {
      final page = await pumpDetailPage(tester, upcomingPage());

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await settle(tester);

      expect(locationOf(page), AppRoutes.tournamentDiscoveryList);
    });
  });

  group('missão de explorar', () {
    testWidgets('conta uma vez por visita', (tester) async {
      final data = gameDayPage();
      await pumpDetailPage(tester, data);
      await tester.pump(const Duration(seconds: 61));

      expect(data.missions, ['u-me']);
    });

    testWidgets('deslogado não conta', (tester) async {
      final data = upcomingPage(signedIn: false);
      await pumpDetailPage(tester, data);

      expect(data.missions, isEmpty);
    });
  });

  group('sem torneio na mão', () {
    testWidgets('carregando mostra o esqueleto', (tester) async {
      await pumpDetailPage(
        tester,
        PageData(tournamentStream: () => const Stream.empty()),
      );

      expect(find.byType(PosterSkeleton), findsOneWidget);
    });

    testWidgets('não encontrado avisa e volta', (tester) async {
      final page = await pumpDetailPage(tester, PageData());

      expect(find.text('Torneio não encontrado'), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await settle(tester);
      expect(locationOf(page), AppRoutes.tournamentDiscoveryList);
    });

    testWidgets('erro não vaza detalhe técnico e deixa tentar de novo', (
      tester,
    ) async {
      final data = PageData(
        tournamentStream: () => Stream.error(StateError('segredo-interno')),
      );
      await pumpDetailPage(tester, data);

      expect(find.text('Não foi possível carregar'), findsOneWidget);
      expect(_screenText(tester), isNot(contains('segredo-interno')));

      await tester.tap(find.text('Tentar novamente'));
      await settle(tester);
      expect(data.tournamentReads, 2);
    });
  });

  group('cabe na tela', () {
    final moments = <String, PageData Function()>{
      'antes': upcomingPage,
      'dia do jogo': () => gameDayPage(
        registrations: unpaidFem,
        extraCards: [decidedMixFinal()],
      ),
      'evento': () => runningPage(extraCards: [decidedMixFinal()]),
      'concluído': () => finishedPage(
        invite: reviewInvite(TournamentReviewInviteStatus.pending),
        prizeDraw: closedDraw,
        liveStream: liveStreamOn,
      ),
      'cancelado': () => cancelledPage(registrations: paidFem),
    };
    for (final MapEntry(key: moment, value: build) in moments.entries) {
      for (final env in posterEnvs) {
        testWidgets('$moment · ${envName(env)}', (tester) async {
          await pumpDetailPage(
            tester,
            build(),
            theme: env.theme,
            size: env.size,
            textScale: env.textScale,
          );
          expect(tester.takeException(), isNull);

          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          _expectLastRowAboveBar(tester);
        });
      }
    }

    testWidgets('no tablet a leitura tem largura de coluna', (tester) async {
      for (final build in [upcomingPage, gameDayPage]) {
        await pumpDetailPage(tester, build(), size: const Size(1024, 3000));

        final info = tester.getRect(find.byType(PosterInfoGroup));
        expect(
          info.width,
          lessThanOrEqualTo(NexaBreakpoints.readableContentWidth),
        );
        expect(info.center.dx, moreOrLessEquals(512, epsilon: 1));
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });
}

Future<void> _scrollToEnd(WidgetTester tester) async {
  final scrollable = tester.state<ScrollableState>(
    find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  // O fim é estimado enquanto as seções não foram montadas: repete.
  for (var i = 0; i < 12; i++) {
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// No fim da rolagem o grupo de informações fica inteiro acima da barra.
void _expectLastRowAboveBar(WidgetTester tester) {
  final screen = tester.view.physicalSize.height;
  final button = find.descendant(
    of: find.byType(PosterActionBar),
    matching: find.byType(Text),
  );
  final limit = button.evaluate().isEmpty
      ? screen
      : tester.getTopLeft(button.first).dy;
  expect(
    tester.getBottomLeft(find.byType(PosterInfoGroup)).dy,
    lessThanOrEqualTo(limit),
  );
}
