import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record.dart';
import 'package:nexago_app/features/arenas/presentation/peladas_list.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_match_history_page.dart';

import 'peladas_sumula_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `PELADAS_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['PELADAS_SHOTS'];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    initializeNexagoEventTimezone();
    await initializeDateFormatting('pt_BR');
    if (outDir != null) await loadSumulaFonts();
  });

  Future<void> save(
    WidgetTester tester,
    String name, {
    Duration wait = const Duration(milliseconds: 400),
  }) async {
    // Sem isto as fotos saem em branco: no teste elas não decodificam sós.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pump(wait);
    final layer = tester.binding.rootElement!.renderObject!.debugLayer;
    final view = tester.binding.renderViews.first;
    await tester.runAsync(() async {
      final image = await (layer! as OffsetLayer).toImage(
        Offset.zero & view.size,
        pixelRatio: 2,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(outDir!).create(recursive: true);
      await File('$outDir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  void shot(
    String name, {
    bool empty = false,
    bool history = false,
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    double scroll = 0,
    Duration wait = const Duration(milliseconds: 400),
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      await pumpSumula(
        tester,
        history
            ? const AthleteMatchHistoryPage()
            : const PeladasHistoryPage(userId: sumulaMe),
        peladas: empty
            ? const <SavedBookingResult>[]
            : [if (history) sumulaPending(), ...sumulaPeladas()],
        overrides: [
          if (history) ...[
            matchHistoryTabProvider.overrideWith(
              (ref) => MatchHistoryTab.peladas,
            ),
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
          ],
        ],
        brightness: brightness,
        size: size,
        textScale: textScale,
      );
      if (scroll != 0) {
        final position = sumulaScroll(tester);
        position.jumpTo(scroll.clamp(0, position.maxScrollExtent));
        await tester.pump();
      }
      await act?.call(tester);
      await save(tester, name, wait: wait);
      debugDisableShadows = true;
    });
  }

  Future<void> open(WidgetTester tester, String id) async {
    await tapSumula(tester, id);
    await settleSumula(tester);
  }

  for (final (theme, brightness) in [
    ('escuro', Brightness.dark),
    ('claro', Brightness.light),
  ]) {
    shot('$theme-lista', brightness: brightness);
    shot('$theme-fim', brightness: brightness, scroll: 99999);
    shot(
      '$theme-aberta-1',
      brightness: brightness,
      act: (tester) => open(tester, '1'),
    );
    shot(
      '$theme-aberta-4',
      brightness: brightness,
      act: (tester) => open(tester, '4'),
    );
    shot(
      '$theme-aberta-2',
      brightness: brightness,
      act: (tester) => open(tester, '2'),
    );
    shot(
      '$theme-aberta-12',
      brightness: brightness,
      act: (tester) => open(tester, '12'),
    );
    shot(
      '$theme-jogo-tocado',
      brightness: brightness,
      act: (tester) async {
        await open(tester, '1');
        await tester.tap(find.byKey(const Key('sumula-game-4')));
        await tester.pump();
      },
    );
    shot(
      '$theme-abrindo',
      brightness: brightness,
      wait: Duration.zero,
      act: (tester) async {
        await tapSumula(tester, '1');
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      },
    );
    shot(
      '$theme-filtro-cerrado',
      brightness: brightness,
      act: (tester) async {
        final pill = find.byKey(const Key('pelada-filter-Arena Cerrado'));
        await tester.ensureVisible(pill);
        await tester.pump();
        await tester.tap(pill);
        await tester.pump();
      },
    );
    shot('$theme-vazio', brightness: brightness, empty: true);
    shot('$theme-historico', brightness: brightness, history: true);
    shot(
      '$theme-historico-pendente-aberta',
      brightness: brightness,
      history: true,
      act: (tester) => open(tester, 'pendente'),
    );
    shot(
      '$theme-historico-vazio',
      brightness: brightness,
      history: true,
      empty: true,
    );
  }
  shot('fonte-130', textScale: 1.3);
  shot('fonte-200', textScale: 2);
  shot('fonte-200-rolada', textScale: 2, scroll: 620);
  shot('fonte-200-vazio', textScale: 2, empty: true, scroll: 200);
  shot(
    'fonte-200-aberta',
    textScale: 2,
    size: const Size(390, 1700),
    act: (tester) => open(tester, '1'),
  );
  shot('tela-320', size: const Size(320, 568), scroll: 300);
  shot(
    'tela-320-aberta',
    size: const Size(320, 844),
    act: (tester) => open(tester, '1'),
  );
  shot('tablet', size: const Size(834, 1194));
  shot(
    'tablet-aberta',
    size: const Size(834, 1194),
    act: (tester) => open(tester, '1'),
  );
}
