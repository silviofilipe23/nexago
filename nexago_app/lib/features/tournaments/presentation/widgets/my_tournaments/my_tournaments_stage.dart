import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../../../domain/my_tournaments_agenda.dart';
import 'my_tournaments_stage_scene.dart';
import 'my_tournaments_style.dart';

const double _searchPillGap = 12;
const double _markToBlock = 22;

/// Medidas do palco para uma cena. Tudo que rola depende da altura saber-se
/// antes do layout, por isso as linhas têm altura calculada e não medida.
class _StageLayout {
  _StageLayout({
    required this.scene,
    required this.width,
    required this.scaler,
    required double topInset,
    required double screenHeight,
  }) : buttonsTop = topInset < 30 ? topInset + 8 : topInset {
    final mark = scene.mark;
    content = titleTop + line(32, 40) + (mark == null ? 14 : 18);
    if (mark != null) {
      // Tela baixa encolhe o marco. "Quadra 3" só cede à largura: a chamada
      // mora em cima da palavra e precisa da largura dela.
      final roomy = mark.wordFirst
          ? 1.0
          : ((screenHeight - 300) / 544).clamp(0.5, 1.0);
      final natural = mark.measure();
      markScale = math.min(roomy, contentWidth / natural);
      markWidth = natural * markScale;
      markHeight = mark.height * markScale;
      noticeWidth = mark.wordFirst
          ? mark.measureWord() * markScale
          : contentWidth;
      markBox = math.max(
        markHeight,
        // A chamada fica acima do marco: os dois precisam caber na faixa.
        scene.hasNotice ? noticeHeight + 14 + _wordHeight(mark) : 0,
      );
      blockTop = content + markBox + mark.descent * markScale + _markToBlock;
    } else {
      blockTop = content;
    }

    final (block, below, collapsed) = switch (scene) {
      MyTournamentsCountdownScene() => (countdownHeight, 32.0, 0.0),
      MyTournamentsMatchScene() => (matchHeight + 13 + 60, 16.0, 80.0),
      MyTournamentsTotalsScene(:final titles, :final podiums) =>
        titles + podiums > 0 ? (68.0, 37.0, 0.0) : (0.0, 22.0, 0.0),
      MyTournamentsMessageScene(:final actionLabel) => (
        line(34, 40) * 2 + (actionLabel == null ? 0 : 24 + 60),
        28.0,
        0.0,
      ),
      MyTournamentsLoadingScene() => (180.0, 32.0, 0.0),
      MyTournamentsSearchScene() => (0.0, 0.0, 0.0),
    };
    if (scene is MyTournamentsSearchScene) {
      min = max = buttonsTop + 62;
    } else {
      min = buttonsTop + 58 + collapsed;
      max = math.max(min, blockTop + block + below);
    }
  }

  final MyTournamentsStageScene scene;
  final double width;
  final TextScaler scaler;
  final double buttonsTop;

  late final double content;
  late final double blockTop;
  late final double min;
  late final double max;
  double markScale = 1;
  double markWidth = 0;
  double markHeight = 0;
  double markBox = 0;
  double noticeWidth = 0;

  double get contentWidth => width - 2 * MyTournamentsMetrics.margin;
  double get titleTop => buttonsTop + 58;
  double get travel => max - min;

  double line(double size, double line) =>
      myTournamentsLine(scaler, size, line);

  double get noticeHeight => math.max(
    48,
    6 + line(17, 22) + 5 + notice.fold(0.0, (sum, l) => sum + _height(l)),
  );

  double _height(_StageText text) =>
      text.lines *
      line(text.style.fontSize!, text.style.fontSize! * text.style.height!);

  /// "Copa Verão, quartas de final" em uma linha. Se não couber, o nome fica
  /// com até duas e a fase desce para a dela.
  late final List<_StageText> notice = _noticeLines();

  List<_StageText> _noticeLines() {
    final s = scene;
    if (s is! MyTournamentsMatchScene) return const [];
    TextStyle style(double size) => myTournamentsSora(
      size,
      size * 4 / 3,
      FontWeight.w600,
      _measureInk,
      spacing: -0.15,
    );
    final maxWidth = noticeWidth - _chevron;
    final phase = s.phaseInline;
    final joined = myTournamentsMeasure(
      s.context,
      style(15),
      scaler,
      maxWidth: maxWidth,
    );
    if (joined.lines == 1) {
      return [(text: s.context, style: style(15), lines: 1)];
    }
    final name = myTournamentsFitName(
      s.day.tournamentName,
      scaler,
      maxWidth: maxWidth,
      sizes: _noticeSizes,
      style: style,
    );
    return [
      (text: s.day.tournamentName, style: name.style, lines: name.lines),
      if (phase.isNotEmpty)
        (
          text: phase[0].toUpperCase() + phase.substring(1),
          style: style(15),
          lines: 1,
        ),
    ];
  }

  /// Nome do torneio na contagem: até duas linhas, longe do botão de ações.
  late final _StageText countdownName = _countdownName();

  _StageText _countdownName() {
    final s = scene as MyTournamentsCountdownScene;
    final name = s.enrollment.displayName;
    final fit = myTournamentsFitName(
      name,
      scaler,
      maxWidth: contentWidth - (s.onMore == null ? 0 : _moreWidth),
      sizes: const [22, 20, 18, 16],
      style: (size) => myTournamentsSora(
        size,
        size * 28 / 22,
        FontWeight.w800,
        _measureInk,
        spacing: -0.45,
      ),
    );
    return (text: name, style: fit.style, lines: fit.lines);
  }

  /// Data e categoria juntas quando cabem em uma linha; senão, uma em cada.
  late final List<_StageText> countdownDates = _countdownDates();

  List<_StageText> _countdownDates() {
    final s = scene as MyTournamentsCountdownScene;
    final parts = [
      myTournamentDateLabel(s.enrollment),
      myTournamentCategory(s.enrollment),
    ].where((t) => t.isNotEmpty).toList();
    if (parts.isEmpty) return const [];
    final style = _smallStyle(FontWeight.w700, _measureInk);
    int linesOf(String text) => myTournamentsMeasure(
      text,
      style,
      scaler,
      maxWidth: contentWidth - _arrowWidth,
    ).lines;
    final joined = _joined(parts);
    if (linesOf(joined) == 1) return [(text: joined, style: style, lines: 1)];
    return [
      for (final part in parts)
        (text: part, style: style, lines: math.min(2, linesOf(part))),
    ];
  }

  double _wordHeight(MyTournamentsStageMark mark) =>
      mark.word.isEmpty || !mark.wordFirst
      ? mark.height * markScale
      : mark.wordSize * 0.73 * markScale;

  double get countdownHeight {
    final s = scene;
    if (s is! MyTournamentsCountdownScene) return 0;
    final dates = countdownDates.fold(0, (sum, t) => sum + t.lines);
    final place = myTournamentPlace(s.enrollment).isEmpty ? 0 : 1;
    // A seta ocupa 56 px embaixo, à direita: o nome termina antes dela.
    final below = math.max(_arrow, (dates + place + 1) * line(14, 21));
    return math.max(92, _height(countdownName) + 4 + below);
  }

  double get matchHeight {
    final s = scene;
    if (s is! MyTournamentsMatchScene) return 0;
    final versus = s.day.opponents.isEmpty ? 0.0 : line(14, 20) + line(21, 28);
    final numbers = _MatchBlock.showsNumbers(s) ? line(13, 18) + 34 : 0.0;
    return versus + numbers + (versus > 0 && numbers > 0 ? 10 : 0);
  }
}

/// A cor muda no meio da troca de fase e não altera a medida: [_fitted] a põe.
const Color _measureInk = AppColors.black;

typedef _StageText = ({String text, TextStyle style, int lines});

const List<double> _noticeSizes = [15, 13.5, 12];
const double _chevron = 18;
const double _arrow = 56;
const double _arrowWidth = _arrow + 12;
const double _moreWidth = 52;

TextStyle _smallStyle(FontWeight weight, Color ink) =>
    myTournamentsSora(14, 21, weight, ink, spacing: -0.1);

Widget _fitted(_StageText text, Color ink) => Text(
  text.text,
  maxLines: text.lines,
  overflow: TextOverflow.ellipsis,
  style: text.style.copyWith(color: ink),
);

String _joined(List<String> parts) =>
    parts.where((p) => p.isNotEmpty).join(', ');

/// O palco: cabeçalho de borda a borda que encolhe ao rolar e se transforma
/// quando muda a fase. Vai como primeiro sliver da tela.
class MyTournamentsStage extends StatefulWidget {
  const MyTournamentsStage({
    super.key,
    required this.scene,
    required this.inset,
    required this.width,
    required this.onBack,
    required this.onSearch,
    required this.searchController,
    required this.searchFocus,
    required this.onSearchChanged,
    required this.onSearchClose,
  });

  final MyTournamentsStageScene scene;

  /// Folga lateral no tablet; a cor segue de borda a borda.
  final double inset;

  /// Largura da coluna de conteúdo.
  final double width;
  final VoidCallback onBack;
  final VoidCallback onSearch;
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSearchClose;

  @override
  State<MyTournamentsStage> createState() => _MyTournamentsStageState();
}

class _MyTournamentsStageState extends State<MyTournamentsStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _change = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 620),
  );
  MyTournamentsStageScene? _previous;

  @override
  void didUpdateWidget(MyTournamentsStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scene.phase == widget.scene.phase) return;
    _previous = oldWidget.scene;
    if (MediaQuery.disableAnimationsOf(context)) {
      _change.value = 1;
    } else {
      _change.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _change.dispose();
    super.dispose();
  }

  _StageLayout _layoutOf(MyTournamentsStageScene scene) => _StageLayout(
    scene: scene,
    width: widget.width,
    scaler: MediaQuery.textScalerOf(context),
    topInset: MediaQuery.viewPaddingOf(context).top,
    screenHeight: MediaQuery.sizeOf(context).height,
  );

  @override
  Widget build(BuildContext context) {
    final to = _layoutOf(widget.scene);
    return AnimatedBuilder(
      animation: _change,
      builder: (context, _) {
        final previous = _change.isAnimating ? _previous : null;
        return SliverPersistentHeader(
          pinned: true,
          delegate: _StageDelegate(
            stage: widget,
            to: to,
            from: previous == null ? null : _layoutOf(previous),
            progress: _change.value,
            colors: context.themeColors,
          ),
        );
      },
    );
  }
}

class _StageDelegate extends SliverPersistentHeaderDelegate {
  _StageDelegate({
    required this.stage,
    required this.to,
    required this.from,
    required this.progress,
    required this.colors,
  });

  final MyTournamentsStage stage;
  final _StageLayout to;
  final _StageLayout? from;
  final double progress;
  final AppThemeColors colors;

  double _lerp(double a, double b) =>
      a + (b - a) * MyTournamentsMetrics.spring.transform(progress);

  @override
  double get minExtent => from == null ? to.min : _lerp(from!.min, to.min);

  @override
  double get maxExtent =>
      math.max(minExtent, from == null ? to.max : _lerp(from!.max, to.max));

  @override
  bool shouldRebuild(_StageDelegate oldDelegate) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool _) {
    final from = this.from;
    final fade = Curves.easeOut.transform((progress * 1.6).clamp(0.0, 1.0));
    // Quem sai some antes de quem entra firmar: dois marcos gigantes
    // sobrepostos não se leem.
    final leaving = 1 - (progress / 0.22).clamp(0.0, 1.0);
    final entering = ((progress - 0.14) / 0.4).clamp(0.0, 1.0);
    final skin = from == null
        ? to.scene.skin(colors)
        : MyTournamentsStageSkin.lerp(
            from.scene.skin(colors),
            to.scene.skin(colors),
            fade,
          );
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: ColoredBox(
        color: skin.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: stage.inset,
              top: 0,
              bottom: 0,
              width: stage.width,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (from != null)
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: leaving,
                            child: _StageContent(
                              key: ValueKey(from.scene.phase),
                              layout: from,
                              offset: math.min(shrinkOffset, from.travel),
                              ink: skin.ink,
                              colors: colors,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned.fill(
                    child: Opacity(
                      opacity: from == null ? 1 : entering,
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          from == null
                              ? 0
                              : 40 *
                                    (1 -
                                        MyTournamentsMetrics.ease.transform(
                                          progress,
                                        )),
                        ),
                        child: _StageContent(
                          key: ValueKey(to.scene.phase),
                          layout: to,
                          offset: math.min(shrinkOffset, to.travel),
                          ink: skin.ink,
                          colors: colors,
                        ),
                      ),
                    ),
                  ),
                  _StageBar(
                    stage: stage,
                    layout: to,
                    offset: math.min(shrinkOffset, to.travel),
                    skin: skin,
                    colors: colors,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Voltar, título e busca: ficam presos no topo.
class _StageBar extends StatelessWidget {
  const _StageBar({
    required this.stage,
    required this.layout,
    required this.offset,
    required this.skin,
    required this.colors,
  });

  final MyTournamentsStage stage;
  final _StageLayout layout;
  final double offset;
  final MyTournamentsStageSkin skin;
  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) {
    final searching = layout.scene is MyTournamentsSearchScene;
    final t = (offset / 80).clamp(0.0, 1.0);
    final scale = 1 - 0.47 * t;
    final titleLine = layout.line(32, 40);
    final landed = layout.buttonsTop + 24 - titleLine * 0.53 / 2;
    final motion = myTournamentsMotion(context, 460);
    return Stack(
      children: [
        Positioned(
          left: MyTournamentsMetrics.margin + (72 - 20) * t,
          top: layout.titleTop + (landed - layout.titleTop) * t,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: searching ? 0 : 1,
              duration: myTournamentsMotion(context, 200),
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topLeft,
                child: Semantics(
                  header: true,
                  child: Text(
                    'Meus torneios',
                    maxLines: 1,
                    style: myTournamentsSora(
                      32,
                      40,
                      FontWeight.w800,
                      skin.ink,
                      spacing: -0.75,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!searching)
          Positioned(
            left: _searchPillGap,
            top: layout.buttonsTop,
            child: MyTournamentsRoundButton(
              icon: Icons.chevron_left_rounded,
              iconSize: 32,
              label: 'Voltar',
              color: skin.ink,
              background: skin.button,
              onTap: stage.onBack,
            ),
          ),
        Positioned(
          right: _searchPillGap,
          top: layout.buttonsTop,
          child: AnimatedContainer(
            key: const Key('my-tournaments-search'),
            duration: motion,
            curve: MyTournamentsMetrics.ease,
            width: searching ? stage.width - 2 * _searchPillGap : 48,
            height: 48,
            // A cor vem do palco já interpolada; aqui só a largura anima.
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: ShapeDecoration(
                color: skin.button,
                shape: const StadiumBorder(),
              ),
              child: Row(
                children: [
                  if (searching)
                    SizedBox(
                      width: 48,
                      child: Icon(Icons.search_rounded, color: skin.ink),
                    )
                  else
                    MyTournamentsRoundButton(
                      icon: Icons.search_rounded,
                      label: 'Buscar torneio',
                      color: skin.ink,
                      onTap: stage.onSearch,
                    ),
                  if (searching) ...[
                    Expanded(
                      child: TextField(
                        controller: stage.searchController,
                        focusNode: stage.searchFocus,
                        autofocus: true,
                        onChanged: stage.onSearchChanged,
                        textInputAction: TextInputAction.search,
                        cursorColor: colors.brandText,
                        style: myTournamentsSora(
                          16,
                          22,
                          FontWeight.w600,
                          colors.onSurface,
                        ),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: 'Nome do torneio',
                          hintMaxLines: 1,
                          hintStyle: myTournamentsSora(
                            16,
                            22,
                            FontWeight.w600,
                            colors.onSurfaceMuted,
                          ),
                        ),
                      ),
                    ),
                    Flexible(
                      flex: 0,
                      child: MyTournamentsRoundButton(
                        icon: Icons.close_rounded,
                        label: 'Fechar busca',
                        color: skin.ink,
                        onTap: stage.onSearchClose,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// O miolo de uma cena: marco e bloco de texto, que sobe com a rolagem.
class _StageContent extends StatelessWidget {
  const _StageContent({
    super.key,
    required this.layout,
    required this.offset,
    required this.ink,
    required this.colors,
  });

  final _StageLayout layout;
  final double offset;
  final Color ink;
  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) {
    final scene = layout.scene;
    if (scene is MyTournamentsSearchScene) return const SizedBox.shrink();
    final fade = ((layout.blockTop - offset - layout.buttonsTop - 42) / 34)
        .clamp(0.0, 1.0);
    const margin = MyTournamentsMetrics.margin;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (scene.mark case final mark?) _mark(mark),
        if (scene is MyTournamentsMatchScene) _notice(scene),
        Positioned(
          left: margin,
          right: margin,
          top: layout.blockTop - offset,
          child: IgnorePointer(
            ignoring: fade < 0.5,
            child: Opacity(
              opacity: fade,
              child: switch (scene) {
                MyTournamentsCountdownScene() => _CountdownBlock(
                  scene: scene,
                  ink: ink,
                  layout: layout,
                ),
                MyTournamentsMatchScene() => _MatchBlock(
                  scene: scene,
                  ink: ink,
                ),
                MyTournamentsTotalsScene() => _TotalsBlock(
                  scene: scene,
                  ink: ink,
                  colors: colors,
                ),
                MyTournamentsMessageScene() => _MessageBlock(
                  scene: scene,
                  ink: ink,
                  layout: layout,
                ),
                MyTournamentsLoadingScene() => const _LoadingBlock(),
                MyTournamentsSearchScene() => const SizedBox.shrink(),
              },
            ),
          ),
        ),
        if (scene is MyTournamentsMatchScene)
          Positioned(
            left: margin,
            right: margin,
            bottom: 16,
            child: MyTournamentsPill(
              label: scene.isNow
                  ? (scene.day.isPlaying ? 'Ver a partida' : 'Ir para a quadra')
                  : 'Ver a partida',
              onTap: scene.onOpenMatch,
              background: scene.isNow ? colors.brand : colors.black,
              foreground: scene.isNow ? colors.black : colors.brand,
              fontSize: 18,
              trailing: Icons.arrow_forward_rounded,
            ),
          ),
      ],
    );
  }

  /// Encolhido, o marco pousa ao lado da busca.
  Widget _mark(MyTournamentsStageMark mark) {
    final t = layout.travel <= 0
        ? 0.0
        : (offset / math.min(190.0, layout.travel)).clamp(0.0, 1.0);
    const rightSlot = 72.0;
    final titleEnd = 72 + layout.line(32, 40) / 40 * 232 * 0.53;
    final room = layout.width - rightSlot - titleEnd - 10;
    final landedScale = [
      44 / layout.markHeight,
      110 / layout.markWidth,
      room / layout.markWidth,
      1.0,
    ].reduce(math.min);
    final scale = 1 + (landedScale - 1) * t;
    final startTop = layout.content + layout.markBox - layout.markHeight;
    final landedTop =
        layout.buttonsTop + 24 - layout.markHeight * landedScale / 2;
    const startLeft = MyTournamentsMetrics.margin;
    final landedLeft =
        layout.width - rightSlot - layout.markWidth * landedScale;
    final s = layout.markScale;

    final number = mark.number.isEmpty
        ? null
        : Text(
            mark.number,
            maxLines: 1,
            softWrap: false,
            textScaler: TextScaler.noScaling,
            style: mark.numberStyle(s, ink),
          );
    final word = mark.word.isEmpty
        ? null
        : Text(
            mark.word,
            maxLines: 1,
            softWrap: false,
            textScaler: TextScaler.noScaling,
            style: mark.wordStyle(s, ink),
          );
    final parts = mark.wordFirst ? [word, number] : [number, word];
    // A tinta do primeiro glifo começa depois da margem dele.
    final bearing = mark.wordFirst || mark.number.isEmpty
        ? -0.015 * mark.wordSize * s
        : -0.015 * mark.numberSize * s;

    return Positioned(
      left: startLeft + (landedLeft - startLeft) * t + bearing * scale,
      top: startTop + (landedTop - startTop) * t,
      width: layout.markWidth,
      height: layout.markHeight,
      child: IgnorePointer(
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topLeft,
          child: Semantics(
            key: const Key('my-tournaments-mark'),
            label: layout.scene.spoken,
            liveRegion: layout.scene.phase == 'call',
            excludeSemantics: true,
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Baseline(
                baseline: layout.markHeight,
                baselineType: TextBaseline.alphabetic,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    ?parts.first,
                    if (number != null && word != null)
                      SizedBox(width: mark.gap * s),
                    ?parts.last,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _notice(MyTournamentsMatchScene scene) {
    final opacity = (1 - offset / 50).clamp(0.0, 1.0);
    return Positioned(
      left: MyTournamentsMetrics.margin,
      top: layout.content - offset,
      width: layout.noticeWidth,
      child: IgnorePointer(
        ignoring: opacity < 0.5,
        child: Opacity(
          opacity: opacity,
          child: MyTournamentsPressable(
            key: const Key('my-tournaments-stage-tournament'),
            onTap: scene.onOpenTournament,
            label: '${scene.context}. Ver torneio',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (scene.isNow) ...[
                          const _LiveDot(color: AppColors.live),
                          const SizedBox(width: 10),
                        ],
                        Flexible(
                          child: Text(
                            scene.notice,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: myTournamentsSora(
                              17,
                              22,
                              FontWeight.w800,
                              ink,
                              spacing: -0.25,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    for (final text in layout.notice)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Flexible(child: _fitted(text, ink)),
                          if (text == layout.notice.last)
                            Icon(
                              Icons.chevron_right_rounded,
                              size: _chevron,
                              color: ink,
                            )
                          else
                            const SizedBox(width: _chevron),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CountdownBlock extends StatelessWidget {
  const _CountdownBlock({
    required this.scene,
    required this.ink,
    required this.layout,
  });

  final MyTournamentsCountdownScene scene;
  final Color ink;
  final _StageLayout layout;

  @override
  Widget build(BuildContext context) {
    final e = scene.enrollment;
    final place = myTournamentPlace(e);
    final dates = _joined([myTournamentDateLabel(e), myTournamentCategory(e)]);
    final status = myTournamentStatusOf(e);
    final team = e.registration.teamName?.trim() ?? '';
    final confirmed = status.tone == MyTournamentTone.confirmed;
    final more = scene.onMore;

    Text small(String text, FontWeight weight) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _smallStyle(weight, ink),
    );

    return Stack(
      children: [
        MyTournamentsPressable(
          key: const Key('my-tournaments-stage-open'),
          onTap: scene.onOpen,
          pressedScale: 0.98,
          label: 'Ver ${_joined([e.displayName, dates, place, status.label])}',
          child: SizedBox(
            height: layout.countdownHeight,
            width: double.infinity,
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        right: more == null ? 0 : _moreWidth,
                      ),
                      child: _fitted(layout.countdownName, ink),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(right: _arrowWidth),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final text in layout.countdownDates)
                            _fitted(text, ink),
                          if (place.isNotEmpty) small(place, FontWeight.w600),
                          Row(
                            children: [
                              if (team.isNotEmpty) ...[
                                Flexible(child: small(team, FontWeight.w600)),
                                const SizedBox(width: 14),
                              ],
                              Icon(
                                confirmed
                                    ? Icons.check_rounded
                                    : Icons.schedule_rounded,
                                size: 17,
                                color: ink,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: small(status.label, FontWeight.w600),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: _arrow,
                    height: _arrow,
                    decoration: BoxDecoration(
                      color: context.themeColors.black,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: context.themeColors.brand,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (more != null)
          Positioned(
            right: -10,
            top: -12,
            child: MyTournamentsRoundButton(
              icon: Icons.more_vert_rounded,
              label: 'Mais ações de ${e.displayName}',
              color: ink,
              onTap: more,
            ),
          ),
      ],
    );
  }
}

class _MatchBlock extends StatelessWidget {
  const _MatchBlock({required this.scene, required this.ink});

  final MyTournamentsMatchScene scene;
  final Color ink;

  static bool _showsTime(MyTournamentsMatchScene s) =>
      s.isNow && s.timeLabel.isNotEmpty;

  static bool showsNumbers(MyTournamentsMatchScene s) =>
      _showsTime(s) || s.day.results.isNotEmpty;

  static String _record(MyMatchDay day) {
    final wins = day.wins == 1 ? '1 vitória' : '${day.wins} vitórias';
    final losses = day.losses == 1 ? '1 derrota' : '${day.losses} derrotas';
    if (day.losses == 0) return 'Hoje, $wins';
    if (day.wins == 0) return 'Hoje, $losses';
    return 'Hoje, $wins e $losses';
  }

  @override
  Widget build(BuildContext context) {
    final day = scene.day;
    final recent = day.results.length <= 3
        ? day.results
        : day.results.sublist(day.results.length - 3);
    TextStyle small(double size, double line) =>
        myTournamentsSora(size, line, FontWeight.w600, ink, spacing: -0.1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (day.opponents.isNotEmpty) ...[
          Text(
            day.ownTeam.isEmpty ? 'Contra' : '${day.ownTeam} contra',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: small(14, 20),
          ),
          Text(
            day.opponents,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: myTournamentsSora(
              21,
              28,
              FontWeight.w800,
              ink,
              spacing: -0.5,
            ),
          ),
          if (showsNumbers(scene)) const SizedBox(height: 10),
        ],
        if (showsNumbers(scene))
          Row(
            children: [
              if (_showsTime(scene))
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Previsto', style: small(13, 18)),
                    SizedBox(
                      height: 34,
                      child: Text(
                        scene.timeLabel,
                        textScaler: TextScaler.noScaling,
                        style: myTournamentsMono(
                          28,
                          34,
                          FontWeight.w800,
                          ink,
                          spacing: -1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              if (recent.isNotEmpty)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: _showsTime(scene) ? 12 : 0),
                    child: Column(
                      crossAxisAlignment: _showsTime(scene)
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        Text(
                          _record(day),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: small(13, 18),
                        ),
                        SizedBox(
                          height: 34,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final (i, r) in recent.indexed) ...[
                                  if (i > 0) const SizedBox(width: 14),
                                  _ResultChip(
                                    result: r,
                                    ink: ink,
                                    onBrand: !scene.isNow,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Placar de um jogo do dia: ponto cheio na vitória, vazado na derrota.
class _ResultChip extends StatelessWidget {
  const _ResultChip({
    required this.result,
    required this.ink,
    required this.onBrand,
  });

  final MyMatchDayResult result;
  final Color ink;

  /// Sobre o laranja o verde some: o ponto vai na cor do texto.
  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    final score = '${result.ours}×${result.theirs}';
    final color = result.won && !onBrand ? AppColors.win : ink;
    return Semantics(
      label: '${result.won ? 'Vitória' : 'Derrota'} $score',
      excludeSemantics: true,
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: result.won ? color : null,
              border: Border.all(color: color, width: 2),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            score,
            textScaler: TextScaler.noScaling,
            style: myTournamentsMono(
              22,
              34,
              FontWeight.w800,
              ink,
              spacing: -1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalsBlock extends StatelessWidget {
  const _TotalsBlock({
    required this.scene,
    required this.ink,
    required this.colors,
  });

  final MyTournamentsTotalsScene scene;
  final Color ink;
  final AppThemeColors colors;

  Widget _total(int value, String word, Color color) => Semantics(
    label: '$value $word',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '$value',
          textScaler: TextScaler.noScaling,
          style: myTournamentsMono(
            72,
            68,
            FontWeight.w800,
            color,
            spacing: -4.3,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          word,
          textScaler: TextScaler.noScaling,
          style: myTournamentsSora(
            20,
            26,
            FontWeight.w700,
            ink,
            spacing: -0.35,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (scene.titles + scene.podiums == 0) return const SizedBox.shrink();
    return SizedBox(
      height: 68,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            if (scene.titles > 0) ...[
              _total(
                scene.titles,
                scene.titles == 1 ? 'título' : 'títulos',
                colors.mtGold,
              ),
              const SizedBox(width: 34),
            ],
            _total(scene.podiums, scene.podiums == 1 ? 'pódio' : 'pódios', ink),
          ],
        ),
      ),
    );
  }
}

class _MessageBlock extends StatelessWidget {
  const _MessageBlock({
    required this.scene,
    required this.ink,
    required this.layout,
  });

  final MyTournamentsMessageScene scene;
  final Color ink;
  final _StageLayout layout;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: layout.line(34, 40) * 2,
          child: Align(
            alignment: Alignment.topLeft,
            child: Text(
              scene.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: myTournamentsSora(
                34,
                40,
                FontWeight.w800,
                ink,
                spacing: -0.85,
              ),
            ),
          ),
        ),
        if (scene.actionLabel case final label?) ...[
          const SizedBox(height: 24),
          MyTournamentsPill(
            label: label,
            onTap: scene.onAction,
            background: colors.brand,
            foreground: colors.black,
          ),
        ],
      ],
    );
  }
}

class _LoadingBlock extends StatelessWidget {
  const _LoadingBlock();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando seus torneios',
      excludeSemantics: true,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexaSkeleton(width: 210, height: 88, radius: AppRadii.lgAll),
          SizedBox(height: 22),
          NexaSkeleton(width: 250, height: 22),
          SizedBox(height: 12),
          NexaSkeleton(width: 180, height: 14),
        ],
      ),
    );
  }
}

/// Ponto vermelho com onda, enquanto a quadra chama.
class _LiveDot extends StatefulWidget {
  const _LiveDot({required this.color});

  final Color color;

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave.value = 1;
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = DecoratedBox(
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    );
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: SizedBox.square(
        dimension: 12,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            FadeTransition(
              opacity: Tween<double>(begin: 0.7, end: 0).animate(_wave),
              child: ScaleTransition(
                scale: Tween<double>(begin: 1, end: 3.2).animate(_wave),
                child: dot,
              ),
            ),
            dot,
          ],
        ),
      ),
    );
  }
}
