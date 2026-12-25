import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage.dart';

// Páginas escritas à mão pelo contrato, com os dados do desenho aprovado.

ScoreboardFollow followOf(int game, {required bool isFollowing}) =>
    ScoreboardFollow(
      isFollowing: isFollowing,
      label: isFollowing
          ? 'Placar na tela bloqueada'
          : 'Seguir na tela bloqueada',
      semanticsLabel: isFollowing
          ? 'Deixar de seguir o jogo $game'
          : 'Seguir o jogo $game, o placar vai para a tela bloqueada',
    );

final livePage = ScoreboardStagePage(
  matchId: 'm9',
  state: ScoreboardMatchState.live,
  kind: ScoreboardStageKind.score,
  courtLabel: 'Quadra 1',
  gameLabel: 'Jogo 9',
  statusLabel: 'Ao vivo desde 14:52',
  statusTone: ScoreboardStatusTone.live,
  phaseLabel: 'Grupo A, set único',
  sideA: const ScoreboardStageSide(
    name: 'Nina e\u00a0Carol',
    score: '14',
    isServing: true,
  ),
  sideB: const ScoreboardStageSide(name: 'Sol e\u00a0Vivi', score: '11'),
  infoLine: 'Depois, nesta quadra: jogo 12',
  follow: followOf(9, isFollowing: true),
  shortLabel: 'jogo 9, Quadra 1',
  semanticsLabel: 'Jogo 9, Nina e Carol contra Sol e Vivi, ao vivo, 14 a 11',
);

/// Melhor de 3, com nomes que pedem duas linhas.
final liveBestOfThreePage = ScoreboardStagePage(
  matchId: 'm10',
  state: ScoreboardMatchState.live,
  kind: ScoreboardStageKind.score,
  courtLabel: 'Quadra 2',
  gameLabel: 'Jogo 10',
  statusLabel: 'Ao vivo desde 14:55',
  statusTone: ScoreboardStatusTone.live,
  phaseLabel: 'Semifinal, 2º set',
  sideA: const ScoreboardStageSide(
    name: 'Tati e\u00a0Mel',
    score: '16',
    setsLabel: '1 set',
  ),
  sideB: const ScoreboardStageSide(
    name: 'Maria Eduarda e\u00a0Ana Carolina',
    score: '18',
    setsLabel: '0 sets',
    isServing: true,
  ),
  infoLine: 'Sets 1 a 0, parcial 21 a 19',
  follow: followOf(10, isFollowing: false),
  shortLabel: 'jogo 10, Quadra 2',
  semanticsLabel: 'Jogo 10, Tati e Mel contra Maria Eduarda e Ana Carolina',
);

const donePage = ScoreboardStagePage(
  matchId: 'm5',
  state: ScoreboardMatchState.done,
  kind: ScoreboardStageKind.score,
  courtLabel: 'Quadra 1',
  gameLabel: 'Jogo 5',
  statusLabel: 'Encerrado',
  statusTone: ScoreboardStatusTone.quiet,
  phaseLabel: 'Grupo A, set único',
  sideA: ScoreboardStageSide(
    name: 'Bia e\u00a0Lu',
    score: '19',
    isMine: true,
    isDimmed: true,
  ),
  sideB: ScoreboardStageSide(name: 'Sol e\u00a0Vivi', score: '21'),
  shortLabel: 'jogo 5, Quadra 1',
  semanticsLabel: 'Jogo 5, encerrado, 19 a 21',
);

final clockPage = ScoreboardStagePage(
  matchId: 'm1',
  state: ScoreboardMatchState.scheduled,
  kind: ScoreboardStageKind.clock,
  courtLabel: 'Quadra 1',
  gameLabel: 'Jogo 1',
  statusLabel: 'Seu primeiro jogo',
  statusTone: ScoreboardStatusTone.mine,
  phaseLabel: 'Grupo A, set único',
  sideA: const ScoreboardStageSide(
    name: 'Bia e\u00a0Lu',
    score: '',
    isMine: true,
  ),
  sideB: const ScoreboardStageSide(name: 'Nina e\u00a0Carol', score: ''),
  clockCaption: 'Previsto para hoje',
  clockTime: '09:00',
  chance: const ScoreboardChance(percentA: 54, percentB: 46),
  follow: followOf(1, isFollowing: false),
  shortLabel: 'jogo 1, Quadra 1',
  semanticsLabel: 'Jogo 1, Bia e Lu contra Nina e Carol, previsto 09:00',
);

/// Outra página de relógio, sem a chance.
final clockWithoutChancePage = ScoreboardStagePage(
  matchId: 'm2',
  state: ScoreboardMatchState.scheduled,
  kind: ScoreboardStageKind.clock,
  courtLabel: 'Quadra 2',
  gameLabel: 'Jogo 2',
  statusLabel: 'Agendado',
  statusTone: ScoreboardStatusTone.quiet,
  phaseLabel: 'Grupo B, set único',
  sideA: const ScoreboardStageSide(name: 'Duda e\u00a0Jô', score: ''),
  sideB: const ScoreboardStageSide(name: 'Tati e\u00a0Mel', score: ''),
  clockCaption: 'Previsto para hoje',
  clockTime: '09:00',
  follow: followOf(2, isFollowing: false),
  shortLabel: 'jogo 2, Quadra 2',
  semanticsLabel: 'Jogo 2, Duda e Jô contra Tati e Mel, previsto 09:00',
);

/// Falta um lado e a hora; veio da lista.
const pendingPinnedPage = ScoreboardStagePage(
  matchId: 'm14',
  state: ScoreboardMatchState.pending,
  kind: ScoreboardStageKind.clock,
  courtLabel: 'Quadra a definir',
  gameLabel: 'Jogo 14',
  statusLabel: 'A definir',
  statusTone: ScoreboardStatusTone.quiet,
  phaseLabel: 'Semifinal, melhor de 3',
  sideA: ScoreboardStageSide(name: '1º do Grupo A', score: ''),
  sideB: ScoreboardStageSide(name: 'Vencedor do jogo 13', score: ''),
  clockCaption: 'Horário a definir',
  clockTime: '--:--',
  isPinned: true,
  shortLabel: 'jogo 14, quadra a definir',
  semanticsLabel: 'Jogo 14, a definir',
);

final goldPage = ScoreboardStagePage(
  matchId: 'm16',
  state: ScoreboardMatchState.live,
  kind: ScoreboardStageKind.score,
  courtLabel: 'Quadra Central',
  gameLabel: 'Jogo 16',
  statusLabel: 'Ao vivo desde 11:06',
  statusTone: ScoreboardStatusTone.live,
  phaseLabel: 'Final, 2º set',
  sideA: const ScoreboardStageSide(
    name: 'Sol e\u00a0Vivi',
    score: '12',
    setsLabel: '1 set',
  ),
  sideB: const ScoreboardStageSide(
    name: 'Bia e\u00a0Lu',
    score: '14',
    setsLabel: '0 sets',
    isMine: true,
    isServing: true,
  ),
  infoLine: 'Sets 1 a 0, parcial 21 a 19',
  isGold: true,
  follow: followOf(16, isFollowing: true),
  shortLabel: 'jogo 16, Quadra Central',
  semanticsLabel: 'Jogo 16, final, 12 a 14',
);

ScoreboardStripCard stripCard(
  int game, {
  ScoreboardStripTone tone = ScoreboardStripTone.neutral,
  bool isWide = false,
}) => ScoreboardStripCard(
  matchId: 'm$game',
  caption: 'Quadra ${game - 8}, jogo $game',
  lines: [
    ScoreboardStripLine(
      label: 'Tati e Mel',
      score: '16',
      sets: isWide ? '21 18' : '',
    ),
    ScoreboardStripLine(
      label: 'Maria E. e Ana C.',
      score: '18',
      sets: isWide ? '19 21' : '',
    ),
  ],
  semanticsLabel: 'Voltar ao palco no jogo $game',
  isLive: true,
  tone: tone,
  isWide: isWide,
);

const safeArea = EdgeInsets.only(top: 59, bottom: 34);

ScoreboardMetrics metricsFor({
  Size size = const Size(390, 844),
  ScoreboardPeek peek = ScoreboardPeek.results,
}) => ScoreboardMetrics.resolve(size: size, padding: safeArea, peek: peek);

/// O que o palco avisou, na ordem.
class StageCalls {
  final List<String> log = [];
}

/// O palco do jeito que o corpo o usa: preso no alto, com a altura da
/// rolagem e a página acesa acompanhando o arraste. Por baixo, um retângulo
/// no lugar da folha.
class StageHarness extends StatefulWidget {
  const StageHarness({
    super.key,
    required this.pages,
    required this.metrics,
    required this.offset,
    required this.calls,
    this.strip = const [],
  });

  final List<ScoreboardStagePage> pages;
  final List<ScoreboardStripCard> strip;
  final ScoreboardMetrics metrics;
  final double offset;
  final StageCalls calls;

  @override
  State<StageHarness> createState() => _StageHarnessState();
}

class _StageHarnessState extends State<StageHarness> {
  final _controller = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final page = _controller.page?.round() ?? 0;
      if (page != _page) setState(() => _page = page);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final log = widget.calls.log;
    final palette = ScoreboardPalette.of(context);
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: widget.metrics.stageHeight(widget.offset),
          child: ScoreboardStage(
            pages: widget.pages,
            strip: widget.strip,
            metrics: widget.metrics,
            offset: widget.offset,
            pageController: _controller,
            currentPage: _page,
            semanticsLabel: 'Em quadra agora',
            onOpenMatch: (id) => log.add('open $id'),
            onToggleFollow: (id) => log.add('follow $id'),
            onToggleZoom: () => log.add('zoom'),
            onNextPage: () => log.add('next'),
            onStripTap: (id) => log.add('strip $id'),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          top: widget.metrics.sheetTop(widget.offset),
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.sheet,
                boxShadow: palette.sheetShadow,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(ScoreboardMetrics.sheetCorner),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;
const _shotKey = ValueKey('stage-shot');

Future<StageCalls> pumpStage(
  WidgetTester tester, {
  required List<ScoreboardStagePage> pages,
  List<ScoreboardStripCard> strip = const [],
  ScoreboardMetrics? metrics,
  double Function(ScoreboardMetrics m)? at,
  Brightness brightness = Brightness.dark,
  bool reduceMotion = true,
  StageCalls? calls,
}) async {
  final resolved = metrics ?? metricsFor();
  final recorded = calls ?? StageCalls();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = resolved.size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? _darkTheme : _lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          padding: safeArea,
          viewPadding: safeArea,
        ),
        child: AppTextScale(child: child ?? const SizedBox.shrink()),
      ),
      home: RepaintBoundary(
        key: _shotKey,
        child: Material(
          child: StageHarness(
            pages: pages,
            strip: strip,
            metrics: resolved,
            offset: at?.call(resolved) ?? resolved.midOffset,
            calls: recorded,
          ),
        ),
      ),
    ),
  );
  return recorded;
}

/// Sora e JetBrains Mono reais. Chamar no `setUpAll`.
Future<void> loadStageFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  await Future.wait([sora.load(), mono.load()]);
}

Future<void> saveStageShot(WidgetTester tester, String path) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_shotKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
}
