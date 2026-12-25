import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/category_scoreboard_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_head.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage.dart';

import 'sheet_test_support.dart';
import 'sheet_view_fixtures.dart';

/// A tela montada e o que ela pediu a quem a usa.
class BodyHarness {
  BodyHarness(this.tester);

  final WidgetTester tester;

  /// Pedidos, na ordem: "partida j8", "fixar j12"…
  final calls = <String>[];
  final _view = ValueNotifier<CategoryScoreboardView>(saturday);

  // No iPhone do desenho, com o bloco laranja.
  static const mid = 94.0;
  static const high = 370.0;

  Future<void> open(
    CategoryScoreboardView view, {
    Brightness brightness = Brightness.dark,
    bool reduceMotion = false,
    TargetPlatform platform = TargetPlatform.iOS,
  }) async {
    _view.value = view;
    await tester.pumpWidget(
      scoreboardApp(
        ScrollConfiguration(
          behavior: _PlatformScroll(platform),
          child: ValueListenableBuilder(
            valueListenable: _view,
            builder: (_, view, _) => _body(view),
          ),
        ),
        brightness: brightness,
        reduceMotion: reduceMotion,
      ),
    );
    await settleFor(tester, 300);
  }

  Widget _body(CategoryScoreboardView view) => CategoryScoreboardBody(
    view: view,
    categoryName: categoryName,
    categoryMeta: categoryMeta,
    tabs: [
      for (final (index, label) in ['Partidas', 'Grupos', 'Chave'].indexed)
        ScoreboardDockTab(
          label: label,
          isSelected: index == 0,
          onTap: () => calls.add('visão $label'),
        ),
    ],
    onBack: () => calls.add('voltar'),
    onOpenMatch: (id) => calls.add('partida $id'),
    onToggleFollow: (id) => calls.add('seguir $id'),
    onSelectFilter: (id) => calls.add('filtro $id'),
    onPinMatch: (id) => calls.add('fixar $id'),
    onUnpinMatch: () => calls.add('desafixar'),
  );

  /// Chega dado novo, sem deixar o tempo passar.
  Future<void> update(CategoryScoreboardView view) async {
    _view.value = view;
    await tester.pump();
  }

  ScrollPosition get position => tester
      .stateList<ScrollableState>(
        find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ),
      )
      .first
      .position;

  double get offset => position.pixels;
  double get headTop => tester.getTopLeft(find.byType(ScoreboardSheetHead)).dy;
  double get dockTop => tester.getTopLeft(find.byType(ScoreboardDock)).dy;
  ScoreboardStage get stage => tester.widget(find.byType(ScoreboardStage));
  String get shownMatchId => stage.pages[stage.currentPage].matchId;

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await settleFor(tester);
  }

  /// Arraste lento, sem embalo no fim. Negativo sobe a folha.
  Future<void> dragSlowly(Offset from, double dy) async {
    final gesture = await tester.startGesture(from);
    const steps = 20;
    // O primeiro passo vence a folga do reconhecimento do gesto.
    await gesture.moveBy(Offset(0, dy.sign * kTouchSlopForTest));
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(Offset(0, dy / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await settleFor(tester);
  }

  /// Peteleco de 40 px na cabeça da folha, no ritmo de um dedo: menos que a
  /// distância que troca de encaixe sem embalo.
  Future<void> flickHeadUp() async {
    const frame = Duration(milliseconds: 8);
    const steps = 5;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ScoreboardSheetHead)),
    );
    for (var i = 1; i <= steps; i++) {
      await gesture.moveBy(const Offset(0, -8), timeStamp: frame * i);
    }
    await gesture.up(timeStamp: frame * steps);
    await tester.pump();
  }

  Future<void> goHigh() => tap(find.byType(ScoreboardSheetHead));
}

const kTouchSlopForTest = 18.0;

class _PlatformScroll extends MaterialScrollBehavior {
  const _PlatformScroll(this.platform);

  final TargetPlatform platform;

  @override
  TargetPlatform getPlatform(BuildContext context) => platform;
}
