import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_providers.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_enrolled_album_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_search_results.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/tournament_enrolled_album_body.dart';

import 'album_chrome_test_support.dart' show loadAlbumFonts, useScreen;
import 'enrolled_album_fixtures.dart';
import 'enrolled_album_page_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  AsyncValue<EnrolledAlbumView?> ready([
    AlbumFixtureViewer viewer = AlbumFixtureViewer.bia,
  ]) => AsyncData(albumFixtureView(viewer: viewer));

  final failed = AsyncError<EnrolledAlbumView?>(
    Exception('[cloud_firestore/internal] x'),
    StackTrace.empty,
  );

  Map<String, AsyncValue<EnrolledAlbumView?>> states() => {
    'carregando': const AsyncLoading(),
    'erro': failed,
    'não encontrado': const AsyncData(null),
    'escondida': AsyncData(albumHiddenView),
    'sem categoria': AsyncData(albumNoCategoriesView),
    'pronta': ready(),
  };

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settleAlbum(tester);
  }

  final back = find.byIcon(Icons.arrow_back_rounded);

  group('estados', () {
    testWidgets('carregando mostra a silhueta', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(tester, const AsyncLoading());
      expect(find.byType(AlbumSkeleton), findsOneWidget);
    });

    testWidgets('não encontrado, escondida e sem categoria', (tester) async {
      useScreen(tester);
      for (final (value, text) in [
        (states()['não encontrado']!, 'Torneio não encontrado'),
        (states()['escondida']!, 'O organizador ainda não abriu a lista'),
        (states()['sem categoria']!, 'Ainda não há categorias'),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await pumpAlbumPage(tester, value);
        expect(find.text(text), findsOneWidget);
        expect(find.byType(TournamentEnrolledAlbumBody), findsNothing);
        expect(find.byIcon(Icons.search_rounded), findsNothing);
      }
    });

    for (final name in [
      'carregando',
      'erro',
      'não encontrado',
      'escondida',
      'sem categoria',
      'pronta',
    ]) {
      testWidgets('voltar funciona: $name', (tester) async {
        useScreen(tester);
        await pumpAlbumPage(tester, states()[name]!);
        await tapOn(tester, back);
        expect(find.text('origem'), findsOneWidget);
      });
    }

    testWidgets('aberta por link, voltar cai na vitrine', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(tester, ready(), pushed: false);
      await tapOn(tester, back);
      expect(find.text('vitrine'), findsOneWidget);
    });

    testWidgets('erro fala português e tenta de novo as três fontes', (
      tester,
    ) async {
      useScreen(tester);
      final reads = <String>[];
      Stream<T> read<T>(String name) {
        reads.add(name);
        return Stream.error('x');
      }

      await pumpAlbumPage(
        tester,
        failed,
        overrides: [
          tournamentDetailProvider.overrideWith((ref, id) => read('torneio')),
          tournamentEnrolledTeamsProvider.overrideWith(
            (ref, id) => read('equipes'),
          ),
          tournamentCategoryEnrollmentCountsProvider.overrideWith(
            (ref, id) => read('contagem'),
          ),
        ],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TournamentEnrolledAlbumPage)),
      );
      for (final provider in [
        tournamentDetailProvider('t1'),
        tournamentEnrolledTeamsProvider('t1'),
        tournamentCategoryEnrollmentCountsProvider('t1'),
      ]) {
        addTearDown(container.listen(provider, (_, _) {}).close);
      }
      await settleAlbum(tester);

      expect(
        find.text(
          'Não foi possível carregar as equipes inscritas. '
          'Tente de novo em instantes.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('cloud_firestore'), findsNothing);
      reads.clear();
      await tapOn(tester, find.text('Tentar de novo'));
      expect(reads.toSet(), {'torneio', 'equipes', 'contagem'});
    });

    for (final name in ['carregando', 'erro']) {
      testWidgets('pronta → $name → pronta não perde o lugar', (tester) async {
        useScreen(tester);
        await pumpAlbumPage(tester, ready());
        await tapOn(tester, find.text('Quarteto Misto 4x4'));
        final body = tester.state(find.byType(TournamentEnrolledAlbumBody));

        for (final next in [states()[name]!, ready()]) {
          await sendAlbumView(tester, next);
          expect(
            tester.state(find.byType(TournamentEnrolledAlbumBody)),
            same(body),
          );
          expect(
            tester.widget<AlbumHeader>(find.byType(AlbumHeader)).category.id,
            'quarteto',
          );
        }
      });
    }

    testWidgets('organizador esconde a lista com a tela aberta: ela some', (
      tester,
    ) async {
      useScreen(tester);
      await pumpAlbumPage(tester, ready());
      await sendAlbumView(tester, AsyncData(albumHiddenView));
      expect(find.text('Carol Nunes'), findsNothing);
      expect(
        find.text('O organizador ainda não abriu a lista'),
        findsOneWidget,
      );
    });

    testWidgets('nenhum estado estoura, nos dois temas', (tester) async {
      for (final brightness in Brightness.values) {
        for (final width in const [360.0, 430.0, 820.0]) {
          for (final MapEntry(key: name, :value) in states().entries) {
            await tester.pumpWidget(const SizedBox());
            useScreen(tester, width: width, height: 700, safeAreas: true);
            await pumpAlbumPage(tester, value, brightness: brightness);
            expect(tester.takeException(), isNull, reason: '$name $width');
          }
        }
      }
    });

    testWidgets('ícones da barra de status acompanham o tema', (tester) async {
      useScreen(tester);
      for (final (brightness, icons) in [
        (Brightness.dark, Brightness.light),
        (Brightness.light, Brightness.dark),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await pumpAlbumPage(tester, ready(), brightness: brightness);
        expect(SystemChrome.latestStyle?.statusBarIconBrightness, icons);
      }
    });
  });

  group('o relógio anda com a tela parada', () {
    EnrolledAlbumView refreshingAt(DateTime? instant) {
      final view = albumFixtureView();
      return EnrolledAlbumView(
        tournamentName: view.tournamentName,
        deadlineLine: view.deadlineLine,
        categories: view.categories,
        initialCategoryId: view.initialCategoryId,
        groups: view.groups,
        everyone: view.everyone,
        refreshAt: instant,
      );
    }

    /// Abre a página e devolve as leituras do view, com um relógio que só anda
    /// quando o teste manda.
    Future<({int Function() reads, void Function(Duration) advance})> openAt(
      WidgetTester tester,
      DateTime? Function(int read) refreshAt,
    ) async {
      var now = albumNow;
      var reads = 0;
      useScreen(tester);
      await pumpAlbumPage(
        tester,
        const AsyncLoading(),
        readsRealView: true,
        overrides: [
          enrolledAlbumClockProvider.overrideWithValue(() => now),
          tournamentEnrolledAlbumViewProvider.overrideWith(
            (ref, id) => AsyncData(refreshingAt(refreshAt(++reads))),
          ),
        ],
      );
      expect(reads, 1);
      return (
        reads: () => reads,
        advance: (Duration elapsed) => now = now.add(elapsed),
      );
    }

    const minute = Duration(minutes: 1);

    testWidgets('no instante marcado lê de novo, e só então', (tester) async {
      final page = await openAt(
        tester,
        (read) => read == 1 ? albumNow.add(minute) : null,
      );
      page.advance(const Duration(seconds: 58));
      await tester.pump(const Duration(seconds: 58));
      expect(page.reads(), 1);

      page.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(page.reads(), 2);
    });

    testWidgets('segue para o próximo instante', (tester) async {
      final page = await openAt(
        tester,
        (read) => read < 3 ? albumNow.add(minute * read) : null,
      );
      for (final expected in [2, 3, 3]) {
        page.advance(minute);
        await tester.pump(minute);
        await tester.pump();
        expect(page.reads(), expected);
      }
    });

    testWidgets('instante repetido ou passado não vira laço', (tester) async {
      final page = await openAt(tester, (_) => albumNow.add(minute));
      for (var i = 0; i < 5; i++) {
        page.advance(minute);
        await tester.pump(minute);
        await tester.pump();
      }
      expect(page.reads(), 2);
    });

    testWidgets('relógio do aparelho atrasado: espera o que falta', (
      tester,
    ) async {
      final page = await openAt(
        tester,
        (read) => read == 1 ? albumNow.add(minute) : null,
      );
      page.advance(const Duration(seconds: 30));
      await tester.pump(minute);
      await tester.pump();
      expect(page.reads(), 1);

      page.advance(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(page.reads(), 2);
    });
  });

  group('para onde leva', () {
    testWidgets('atleta e equipe do bloco aberto', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(tester, ready());
      await tapOn(tester, find.text('Carol Nunes'));
      await tapOn(tester, find.text('Dani Farias'));
      expect(find.textContaining('userId=uid-Dani'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await settleAlbum(tester);
      await tapOn(tester, find.text('Ver perfil da dupla'));
      expect(find.text('/competir/duplas/team-fem-ini-2'), findsOneWidget);
    });

    testWidgets('ver minha inscrição', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(tester, ready());
      await tapOn(tester, find.text('Ver minha inscrição'));
      expect(find.textContaining('/torneios/t1/'), findsOneWidget);
      expect(find.textContaining('minha-inscricao'), findsOneWidget);
    });

    testWidgets('a vaga compartilha o convite', (tester) async {
      useScreen(tester, height: 1600);
      final shared = captureShares(tester);
      await pumpAlbumPage(tester, ready());
      await tapOn(tester, find.text('Chamar uma dupla'));

      final message = albumFixtureView().categoryById('fem-ini')!.inviteMessage;
      expect(shared, hasLength(1));
      expect(shared.single, startsWith(message!));
    });

    testWidgets('inscrever e entrar na fila levam a categoria', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(tester, ready(AlbumFixtureViewer.enzo));
      await tapOn(tester, find.text('Inscrever minha dupla'));
      expect(find.textContaining('categoryId=masc-int'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await settleAlbum(tester);
      await tester.ensureVisible(find.text('Misto Livre'));
      await tester.pump();
      await tapOn(tester, find.text('Misto Livre'));
      await tapOn(tester, find.text('Entrar na fila de espera'));
      expect(find.textContaining('categoryId=misto'), findsOneWidget);
    });
  });

  group('barreira de acesso', () {
    testWidgets('perfil incompleto: avisa e vai completar', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(
        tester,
        ready(AlbumFixtureViewer.enzo),
        access: const TournamentAccessState(
          canAccess: false,
          onboardingCompleted: true,
          isProfileComplete: false,
          blockMessage: 'Complete seu perfil para competir.',
        ),
      );
      await tapOn(tester, find.text('Inscrever minha dupla'));

      expect(find.textContaining('categoryId='), findsNothing);
      expect(find.text('Complete seu perfil para competir.'), findsOneWidget);
      expect(find.text('/athlete/profile/complete'), findsOneWidget);
    });

    testWidgets('sem cadastro inicial vai para o começo dele', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(
        tester,
        ready(AlbumFixtureViewer.enzo),
        access: TournamentAccessState.locked,
      );
      await tapOn(tester, find.text('Inscrever minha dupla'));

      expect(find.textContaining('categoryId='), findsNothing);
      expect(find.byType(TournamentEnrolledAlbumPage), findsNothing);
      expect(find.textContaining('Conclua o cadastro'), findsOneWidget);
    });
  });

  group('voltar do aparelho', () {
    testWidgets('fecha a busca antes de sair', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(tester, ready());
      await tapOn(tester, find.byIcon(Icons.search_rounded));
      expect(find.byType(AlbumSearchResults), findsOneWidget);

      await tester.binding.handlePopRoute();
      await settleAlbum(tester);
      expect(find.byType(AlbumSearchResults), findsNothing);
      expect(find.byType(TournamentEnrolledAlbumBody), findsOneWidget);

      await tester.binding.handlePopRoute();
      await settleAlbum(tester);
      expect(find.text('origem'), findsOneWidget);
    });

    testWidgets('com bloco aberto, sai da tela', (tester) async {
      useScreen(tester);
      await pumpAlbumPage(tester, ready());
      await tapOn(tester, find.text('Carol Nunes'));
      await tester.binding.handlePopRoute();
      await settleAlbum(tester);
      expect(find.text('origem'), findsOneWidget);
    });
  });
}
