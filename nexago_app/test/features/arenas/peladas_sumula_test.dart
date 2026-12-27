import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record_providers.dart';
import 'package:nexago_app/features/arenas/domain/pelada.dart';
import 'package:nexago_app/features/arenas/presentation/booking_result_page.dart';
import 'package:nexago_app/features/arenas/presentation/peladas_list.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/pelada/sumula/sumula_card.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_match_history_page.dart';

import 'fake_booking_result_repository.dart';
import 'pelada_tone_contrast.dart';
import 'peladas_sumula_test_support.dart';

const _page = PeladasHistoryPage(userId: sumulaMe);

Finder _row(String id) => find.byKey(Key('pelada-row-$id'));
Finder _openButton(String id) => find.byKey(Key('sumula-open-$id'));
Finder _game(int order) => find.byKey(Key('sumula-game-$order'));
Finder _filter(String name) => find.byKey(Key('pelada-filter-$name'));

List<Override> _historyTab() => [
      matchHistoryTabProvider.overrideWith((ref) => MatchHistoryTab.peladas),
      currentAthleteMatchHistoryBundleProvider.overrideWith(
        (ref) async => AthleteMatchHistoryBundle(
          matches: const [],
          tournaments: const [],
          seasonSummary: AthleteSeasonSummary(
            year: sumulaYear,
            winRatePercent: 0,
            wins: 0,
            losses: 0,
          ),
        ),
      ),
    ];

Future<void> _pumpHistory(
  WidgetTester tester, {
  required List<SavedBookingResult> peladas,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
}) =>
    pumpSumula(
      tester,
      const AthleteMatchHistoryPage(),
      peladas: peladas,
      overrides: _historyTab(),
      brightness: brightness,
      textScale: textScale,
    );

Future<void> _open(WidgetTester tester, String id) async {
  await tapSumula(tester, id);
  await settleSumula(tester);
}

Future<void> _choose(WidgetTester tester, String name) async {
  await tester.ensureVisible(_filter(name));
  await tester.pump();
  await tester.tap(_filter(name));
  await settleSumula(tester);
}

double _height(WidgetTester tester, String id) =>
    tester.getSize(find.byKey(ValueKey(id))).height;

void main() {
  setUpAll(() async {
    initializeNexagoEventTimezone();
    await initializeDateFormatting('pt_BR');
    await loadSumulaFonts();
  });

  group('abrir e fechar', () {
    testWidgets('a linha cresce no lugar e volta aos 100 pontos', (
      tester,
    ) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      expect(_height(tester, '1'), 100);
      expect(find.text('Classificação'), findsNothing);

      await _open(tester, '1');
      expect(_height(tester, '1'), greaterThan(400));
      expect(find.text('Você venceu a pelada'), findsOneWidget);
      expect(find.text('Classificação'), findsOneWidget);
      expect(find.text('Seus jogos'), findsOneWidget);
      expect(find.text('Você & Léo'), findsOneWidget);
      expect(_openButton('1'), findsOneWidget);

      await _open(tester, '1');
      expect(_height(tester, '1'), 100);
      expect(find.text('Classificação'), findsNothing);
    });

    testWidgets('a aberta para logo abaixo do filtro', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      await _open(tester, '5');
      final gap = tester.getTopLeft(find.byKey(const ValueKey('5'))).dy -
          tester.getBottomLeft(_filter('all')).dy;
      expect(gap, inInclusiveRange(0, 16));
    });

    testWidgets('abrir outra fecha a primeira', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      await _open(tester, '1');
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -420),
      );
      await settleSumula(tester);
      await _open(tester, '3');

      expect(_openButton('1'), findsNothing);
      expect(_openButton('3'), findsOneWidget);
      expect(_height(tester, '1'), 100);
      expect(find.text('Você ficou em 2º'), findsOneWidget);
    });

    testWidgets('tocar no meio da abertura volta atrás', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      await tapSumula(tester, '1');
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_height(tester, '1'), greaterThan(110));
      await _open(tester, '1');
      expect(_height(tester, '1'), 100);
      expect(_openButton('1'), findsNothing);
    });

    testWidgets('a pelada aberta que some da lista não deixa rastro', (
      tester,
    ) async {
      final repo = FakeBookingResultRepository(sumulaPeladas());
      await pumpSumula(
        tester,
        _page,
        peladas: const [],
        overrides: [bookingResultRepositoryProvider.overrideWithValue(repo)],
      );
      await _open(tester, '1');
      repo.emit(sumulaPeladas().skip(1).toList());
      await settleSumula(tester);
      expect(_row('1'), findsNothing);
      expect(_height(tester, '2'), 100);
      await _open(tester, '2');
      expect(_openButton('2'), findsOneWidget);
    });

    testWidgets('a animação não reconstrói a lista nem as outras linhas', (
      tester,
    ) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      await tapSumula(tester, '1');
      final rebuilt = <String>[];
      debugOnRebuildDirtyWidget = (element, _) {
        final widget = element.widget;
        if (widget is PeladasListContent || widget is SumulaCard) {
          rebuilt.add('$widget');
        }
      };
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      debugOnRebuildDirtyWidget = null;
      expect(rebuilt, isEmpty);
      await settleSumula(tester);
    });
  });

  group('filtro', () {
    testWidgets('trocar de arena fecha a aberta e mostra só as dela', (
      tester,
    ) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      expect(
        find.descendant(of: _filter('all'), matching: find.text('12')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _filter('Arena Cerrado'),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      await _open(tester, '4');
      expect(_openButton('4'), findsOneWidget);

      await _choose(tester, 'Arena Cerrado');
      expect(_openButton('4'), findsNothing);
      expect(find.byType(SumulaCard), findsNWidgets(2));
      expect(_height(tester, '4'), 100);
      expect(_row('8'), findsOneWidget);
      expect(find.text('1 horário · 1V 3D'), findsOneWidget);
      // A lista recomeça: o primeiro mês logo abaixo do filtro.
      expect(
        tester.getTopLeft(find.text('Dezembro $sumulaYear')).dy,
        greaterThan(tester.getBottomLeft(_filter('Arena Cerrado')).dy),
      );

      await _choose(tester, 'all');
      expect(find.byType(SumulaCard), findsNWidgets(12));
      expect(_openButton('4'), findsNothing);
    });

    testWidgets('gruda sob a barra enquanto a lista passa', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      final before = tester.getTopLeft(_filter('all')).dy;
      sumulaScroll(tester).jumpTo(500);
      await tester.pump();
      await tester.pump();
      final stuck = tester.getTopLeft(_filter('all')).dy;
      expect(stuck, lessThan(before));
      sumulaScroll(tester).jumpTo(900);
      await tester.pump();
      expect(tester.getTopLeft(_filter('all')).dy, stuck);
    });
  });

  group('jogos', () {
    testWidgets('tocar mostra o rival; tocar de novo desfaz', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      await _open(tester, '1');
      expect(find.text('Toque num jogo'), findsOneWidget);

      await tester.tap(_game(4));
      await tester.pump();
      expect(find.text('J4 contra Duda & Caio'), findsOneWidget);
      expect(find.text('Toque num jogo'), findsNothing);

      await tester.tap(_game(2));
      await tester.pump();
      expect(find.text('J2 contra Nanda & Bia'), findsOneWidget);

      await tester.tap(_game(2));
      await tester.pump();
      expect(find.text('Toque num jogo'), findsOneWidget);
    });
  });

  group('ações', () {
    testWidgets('"Ver pelada" leva ao detalhe', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/peladas',
        routes: [
          GoRoute(path: '/peladas', builder: (_, _) => _page),
          GoRoute(
            path: AppRoutes.peladaDetail,
            builder: (_, state) =>
                Text('detalhe ${state.pathParameters['bookingId']}'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bookingResultRepositoryProvider.overrideWithValue(
              FakeBookingResultRepository(sumulaPeladas()),
            ),
            bookingResultUidProvider.overrideWithValue(sumulaMe),
          ],
          child: MaterialApp.router(
            theme: AppTheme.dark,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await _open(tester, '4');
      await tester.tap(_openButton('4'));
      await tester.pumpAndSettle();
      expect(find.text('detalhe 4'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      expect(_openButton('4'), findsOneWidget, reason: 'volta ainda aberta');
    });

    testWidgets('"Compartilhar resultado" abre a arte com o placar salvo', (
      tester,
    ) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      await _open(tester, '1');
      await tester.tap(find.byKey(const Key('sumula-share-1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final page = tester.widget<BookingResultPage>(
        find.byType(BookingResultPage),
      );
      expect(page.args.bookingId, '1');
      expect(page.presetResult?.games.length, 12);
      expect(page.presetSport, 'beachVolleyball');
    });

    testWidgets('o voltar da barra fecha a página', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      await tester.tap(find.byKey(const Key('peladas-back')));
      await tester.pumpAndSettle();
      expect(find.text('antes'), findsOneWidget);
    });

    testWidgets('o voltar do sistema fecha a página, mesmo com uma aberta', (
      tester,
    ) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      await _open(tester, '1');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('antes'), findsOneWidget);
    });
  });

  group('vazio', () {
    testWidgets('na página de Jogar: súmula em branco e reservar', (
      tester,
    ) async {
      await pumpSumula(tester, _page, peladas: const []);
      expect(find.text('Peladas'), findsOneWidget);
      expect(find.text('Nenhuma pelada confirmada ainda'), findsOneWidget);
      expect(
        find.text(
          'Seus jogos avulsos aparecem aqui depois que você lança o placar '
          'de uma reserva',
        ),
        findsOneWidget,
      );
      expect(find.text('Reservar horário'), findsOneWidget);
      expect(_filter('all'), findsNothing);
    });

    testWidgets('no Histórico', (tester) async {
      await _pumpHistory(tester, peladas: const []);
      expect(find.text('Nenhuma pelada confirmada ainda'), findsOneWidget);
      expect(find.byKey(const Key('peladas-empty-reserve')), findsOneWidget);
    });

    testWidgets('no de outro atleta não há o que reservar', (tester) async {
      await pumpSumula(
        tester,
        const PeladasHistoryPage(userId: 'outro'),
        peladas: const [],
      );
      expect(find.text('Nenhuma pelada confirmada ainda'), findsOneWidget);
      expect(find.byKey(const Key('peladas-empty-reserve')), findsNothing);
    });
  });

  testWidgets('no de outro atleta o nome dele entra no lugar de "Você"', (
    tester,
  ) async {
    await pumpSumula(
      tester,
      PeladasHistoryPage(userId: sumulaPlayer('Léo').id),
      peladas: sumulaPeladas(),
      viewer: 'visitante',
    );
    await _open(tester, '1');
    expect(find.text('Léo venceu a pelada'), findsOneWidget);
    expect(find.text('Jogos'), findsWidgets);
    expect(find.text('Seus jogos'), findsNothing);
    expect(find.textContaining('Você'), findsNothing);
  });

  group('pendente no Histórico', () {
    final all = [sumulaPending(), ...sumulaPeladas()];

    testWidgets('selo só nela, fora da conta do ano, e o chip continua', (
      tester,
    ) async {
      await _pumpHistory(tester, peladas: all);
      final tag = peladaStatusTag(sumulaPending()).label;
      expect(
        find.descendant(of: _row('pendente'), matching: find.text(tag)),
        findsOneWidget,
      );
      expect(find.text('● CONFIRMADO'), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('peladas-summary-sessions')))
            .data,
        '12',
      );
      await _choose(tester, 'pending');
      expect(find.byType(SumulaCard), findsOneWidget);
      expect(_row('pendente'), findsOneWidget);
    });

    testWidgets('aberta diz de quem é a vez e leva ao detalhe', (
      tester,
    ) async {
      await _pumpHistory(tester, peladas: all);
      await _open(tester, 'pendente');
      final note = find.byKey(const Key('sumula-status-pendente'));
      expect(note, findsOneWidget);
      expect(
        find.descendant(
          of: note,
          matching: find.text(
            bookingResultViewerStatusLine(sumulaPending(), sumulaMe),
          ),
        ),
        findsOneWidget,
      );
      expect(_openButton('pendente'), findsOneWidget);
    });
  });

  group('movimento reduzido', () {
    testWidgets('abre e fecha num quadro só', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas(), still: true);
      await tapSumula(tester, '1');
      await tester.pump();
      final open = _height(tester, '1');
      expect(open, greaterThan(400));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_height(tester, '1'), open);
      expect(tester.hasRunningAnimations, isFalse);

      await tapSumula(tester, '1');
      await tester.pump();
      expect(_height(tester, '1'), 100);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('acessibilidade', () {
    testWidgets('a linha é um botão falado, com o estado', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      const spoken = 'súmula de sáb, 19 dez. 1º de 4, com Léo. '
          '5 vitórias, 2 derrotas, saldo +18. '
          'Arena Beira Lago, 08:00–10:00, Quadra 2';
      final weekday = peladaDayParts(sumulaPeladas().first).weekday;
      final label = spoken.replaceFirst('sáb', weekday.toLowerCase());
      Matcher row(String verb, {required bool expanded}) => isSemantics(
            label: '$verb $label',
            isButton: true,
            hasTapAction: true,
            hasExpandedState: true,
            isExpanded: expanded,
          );
      expect(
        tester.getSemantics(_row('1')),
        row('Abrir', expanded: false),
      );
      await _open(tester, '1');
      expect(
        tester.getSemantics(_row('1')),
        row('Fechar', expanded: true),
      );
      handle.dispose();
    });

    testWidgets('jogo, classificação e filtro falam uma frase', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      expect(
        tester.getSemantics(_filter('all')),
        isSemantics(label: 'Todas, 12', isButton: true, isSelected: true),
      );
      await _open(tester, '1');
      const game = 'Jogo 4, derrota por 14 a 18 contra Duda & Caio';
      expect(
        tester.getSemantics(_game(4)),
        isSemantics(label: game, isButton: true, isSelected: false),
      );
      await tester.tap(_game(4));
      await tester.pump();
      expect(
        tester.getSemantics(_game(4)),
        isSemantics(label: game, isButton: true, isSelected: true),
      );
      expect(
        tester.getSemantics(find.byKey(const Key('sumula-standing-3'))),
        isSemantics(
          label: '4º, Rafa & Teo. 1 vitória, 3 derrotas, saldo −15',
        ),
      );
      handle.dispose();
    });

    testWidgets('alvos de pelo menos 44 pontos', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      void big(Finder finder) {
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(44), reason: '$finder');
        expect(size.height, greaterThanOrEqualTo(44), reason: '$finder');
      }

      big(find.byKey(const Key('peladas-back')));
      big(_filter('all'));
      await _open(tester, '1');
      for (final order in [1, 2, 3, 4, 7, 8, 9]) {
        big(_game(order));
      }
      big(_openButton('1'));
      big(find.byKey(const Key('sumula-share-1')));
    });
  });

  group('texto', () {
    // O tamanho que sai na tela: 18 pontos no título da linha, sem a redução
    // de 90% do resto do app.
    testWidgets('sai no tamanho do desenho', (tester) async {
      await pumpSumula(tester, _page, peladas: sumulaPeladas());
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.descendant(of: _row('1'), matching: find.text('com Léo')),
          matching: find.byType(RichText),
        ),
      );
      expect(title.textScaler.scale(title.text.style!.fontSize!), 18);
    });

    void expectWhole(WidgetTester tester) {
      expect(tester.takeException(), isNull);
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(PeladasListContent),
          matching: find.byType(RichText),
        ),
      )) {
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: 'cortado: "${paragraph.text.toPlainText()}"',
        );
      }
    }

    for (final (name, size, scale) in [
      ('fonte normal', const Size(390, 844), 1.0),
      ('fonte a 130%', const Size(390, 844), 1.3),
      ('fonte a 200%', const Size(390, 844), 2.0),
      ('fonte a 310%', const Size(390, 844), 3.1),
      ('tela de 320', const Size(320, 568), 1.0),
      ('tela de 320 com fonte a 200%', const Size(320, 568), 2.0),
    ]) {
      testWidgets('nada estoura nem é cortado: $name', (tester) async {
        await pumpSumula(
          tester,
          _page,
          peladas: sumulaPeladas(),
          size: size,
          textScale: scale,
          still: true,
        );
        expectWhole(tester);
        for (final id in ['1', '4']) {
          await tapSumula(tester, id);
          await tester.pump();
          expect(_openButton(id), findsOneWidget);
          expectWhole(tester);
        }
      });
    }

    testWidgets('nem o vazio, com fonte a 200%', (tester) async {
      await pumpSumula(tester, _page, peladas: const [], textScale: 2);
      expectWhole(tester);
    });

    testWidgets('nem a pendente, com fonte a 200%', (tester) async {
      await _pumpHistory(
        tester,
        peladas: [sumulaPending(), ...sumulaPeladas()],
        textScale: 2,
      );
      expectWhole(tester);
      await _open(tester, 'pendente');
      expectWhole(tester);
    });
  });

  for (final brightness in Brightness.values) {
    group('contraste no tema ${brightness.name}', () {
      testWidgets('lista, com pendente', (tester) async {
        await _pumpHistory(
          tester,
          peladas: [sumulaPending(), ...sumulaPeladas()],
          brightness: brightness,
        );
        expect(
          expectSumulaTextLegible(tester, find.byType(PeladasListContent)),
          containsAll([
            peladaStatusTag(sumulaPending()).label,
            'com Léo',
            'Dezembro',
            'Vitórias',
            'Todas',
          ]),
        );
      });

      testWidgets('súmula aberta, com jogo tocado', (tester) async {
        await _pumpHistory(
          tester,
          peladas: [sumulaPending(), ...sumulaPeladas()],
          brightness: brightness,
        );
        await _open(tester, 'pendente');
        await tester.tap(_game(1));
        await tester.pump();
        for (final (part, text) in [
          (find.byKey(const Key('sumula-status-pendente')), null),
          (find.byKey(const Key('sumula-standing-0')), 'Você & Bia'),
          (find.byKey(const Key('sumula-standing-1')), 'Léo & Caio'),
          (_game(1), 'V'),
          (_game(2), 'J2'),
          (_openButton('pendente'), 'Ver pelada'),
          (
            find.byKey(const Key('sumula-share-pendente')),
            'Compartilhar resultado',
          ),
        ]) {
          final checked = expectSumulaTextLegible(tester, part);
          expect(checked, text == null ? isNotEmpty : contains(text));
        }
      });

      testWidgets('vazio', (tester) async {
        await pumpSumula(
          tester,
          _page,
          peladas: const [],
          brightness: brightness,
        );
        expect(
          expectSumulaTextLegible(tester, find.byType(PeladasListContent)),
          contains('Reservar horário'),
        );
      });
    });
  }

  group('textos', () {
    test('a linha diz com quem jogou; sozinho, quantos jogos', () {
      final s = sumulaPeladas().first;
      expect(peladaRowTitle(peladaMineOf(s, sumulaMe)!), 'com Léo');
    });

    test('os outros: primeiro o parceiro, depois pela classificação', () {
      expect(
        [
          for (final p in peladaOthers(sumulaPeladas()[2], sumulaMe))
            p.firstName,
        ],
        ['Duda', 'Léo', 'Caio', 'Nanda', 'Rafa', 'Bia', 'Teo'],
      );
    });

    test('o formato sem a quadra, que já está na linha da data', () {
      expect(
        peladaFormatLine(sumulaPeladas().first, withCourt: false),
        'Vôlei de praia · 4 duplas, rei da quadra',
      );
    });
  });
}
