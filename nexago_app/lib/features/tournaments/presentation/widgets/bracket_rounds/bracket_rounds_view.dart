import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/app_status_views.dart';
import '../../../domain/tournament_bracket_rounds.dart';
import '../../../domain/tournament_bracket_tracks.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_row.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../../domain/tournament_match_display.dart';
import '../tournament_match_card_premium_skin.dart';
import 'bracket_rounds_cards.dart';
import 'bracket_rounds_connectors.dart';
import 'bracket_rounds_layout.dart';
import 'bracket_rounds_rail.dart';
import 'bracket_rounds_track_tabs.dart';

/// "Chave completa": uma fase por página, a próxima em fatia à direita, com os
/// cotovelos ligando cada par ao jogo seguinte.
///
/// Não é um `PageView` com uma lista por página: os conectores atravessam a
/// fronteira entre as páginas e a fase seguinte precisa se realinhar enquanto o
/// dedo anda. É UMA superfície — rolagem vertical por fora, horizontal com
/// física de página por dentro — e a posição de cada card é calculada a partir
/// da página fracionária (ver `bracket_rounds_layout.dart`).
///
/// Na dupla eliminação há uma dessas superfícies por chave, uma de cada vez,
/// com as abas Principal / Repescagem em cima.
class BracketRoundsView extends StatefulWidget {
  const BracketRoundsView({
    super.key,
    required this.rounds,
    required this.cardsById,
    required this.athleteTeamIds,
    required this.onOpenMatch,
    this.initialFocusMatchId,
    this.onOpenInteractiveBracket,
    this.bottomPadding = 0,
    this.now = DateTime.now,
  });

  final BracketRounds rounds;

  /// Cards enriquecidos, por id da partida.
  final Map<String, TournamentMatchCardViewModel> cardsById;
  final Set<String> athleteTeamIds;

  /// Abre o detalhe da partida.
  final ValueChanged<String> onOpenMatch;

  /// Abre na fase deste jogo, com ele visível e em destaque momentâneo.
  final String? initialFocusMatchId;

  /// Árvore interativa da dupla eliminação; `null` esconde o acesso.
  final VoidCallback? onOpenInteractiveBracket;

  /// Folga extra abaixo do trilho (a safe area já é tratada aqui).
  final double bottomPadding;

  /// Relógio injetável: decide "hoje" e a contagem do jogo do atleta.
  final DateTime Function() now;

  @override
  State<BracketRoundsView> createState() => _BracketRoundsViewState();
}

class _BracketRoundsViewState extends State<BracketRoundsView>
    with TickerProviderStateMixin {
  static const _sidePadding = 16.0;
  static const _columnGap = 32.0;

  /// Quanto da próxima fase aparece, já descontado o vão dos conectores.
  static const _peek = 38.0;

  /// Tela larga: coluna com largura de celular e mais fases lado a lado.
  static const _minWideColumn = 340.0;
  static const _maxColumn = 400.0;
  static const _maxLastColumn = 560.0;
  static const _maxRail = 520.0;
  static const _pageCurve = Cubic(0.32, 0.72, 0, 1);
  static const _pageDuration = Duration(milliseconds: 450);

  /// Respiro acima do título: maior sob o fio das abas de chave. Rola junto,
  /// para o conteúdo sumir no próprio fio.
  double get _titleTop => widget.rounds.hasTracks ? 10 : 4;
  static const _fabHeight = 46.0;

  /// Onde o conteúdo se apaga, logo acima do atalho. Entra na reserva de
  /// rolagem: no fim da página nenhum card fica sob o atalho nem apagado.
  static const _fabFade = 24.0;

  ScrollController? _horizontal;
  ScrollController? _vertical;
  late final AnimationController _highlight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
    // O destaque informa "é este aqui": com "reduzir movimento" ele fica
    // parado na tela pelo mesmo tempo, em vez de sumir num piscar.
    animationBehavior: AnimationBehavior.preserve,
  );

  /// Entrada da outra chave, na troca pelas abas.
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );

  /// A chave da dupla eliminação em cena; `null` fora dela.
  BracketTrack? _track;

  /// Jogo pedido para quando as rolagens da sequência atual nascerem.
  String? _openingFocus;
  String? _highlightedId;
  late int _lastPage;
  double _stride = 1;
  _Scene? _scene;

  /// Rolagem vertical lembrada por fase durante um arrasto horizontal.
  final Map<int, double> _anchors = {};

  /// Ida programada até um jogo ou fase.
  ({double fromPage, double fromOffset, int page, double offset})? _glide;
  bool _userScrollsVertically = false;
  bool _syncing = false;

  /// A sequência em cena.
  BracketRounds get _rounds => _sequenceIn(widget.rounds);

  BracketRounds _sequenceIn(BracketRounds all) => all.tracks[_track] ?? all;

  @override
  void initState() {
    super.initState();
    final focus = _openingFocus = widget.initialFocusMatchId;
    _track = _openingTrack();
    _lastPage = _openingPage();
    if (focus != null && _rounds.phaseIndexOfMatch(focus) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _flash(focus);
      });
    }
  }

  BracketTrack? _openingTrack() {
    final all = widget.rounds;
    if (!all.hasTracks) return null;
    final focus = widget.initialFocusMatchId;
    return (focus == null ? null : all.trackOfMatch(focus)) ?? all.track;
  }

  int _openingPage() {
    if (_rounds.isEmpty) return 0;
    final focus = widget.initialFocusMatchId;
    final page = (focus == null ? null : _rounds.phaseIndexOfMatch(focus)) ??
        _rounds.initialPhaseIndex;
    return page.clamp(0, _rounds.phases.length - 1);
  }

  @override
  void didUpdateWidget(BracketRoundsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rounds != widget.rounds) {
      final old = _sequenceIn(oldWidget.rounds);
      if (!widget.rounds.tracks.containsKey(_track)) _track = _openingTrack();
      _keepPhase(old);
    }

    final focus = widget.initialFocusMatchId;
    if (focus != null && focus != oldWidget.initialFocusMatchId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusMatch(focus);
      });
    }
  }

  /// Dado novo do Firestore não tira o atleta da fase que ele está vendo.
  void _keepPhase(BracketRounds old) {
    _anchors.clear();
    if (_rounds.isEmpty) return;
    final key = old.isEmpty
        ? null
        : old.phases[_lastPage.clamp(0, old.phases.length - 1)].key;
    final kept = _rounds.phases.indexWhere((p) => p.key == key);
    final next = kept >= 0 ? kept : _openingPage();
    if (next == _lastPage && old.phases.length == _rounds.phases.length) return;
    _glide = null;
    _lastPage = next;
    final horizontal = _horizontal;
    if (horizontal != null && horizontal.hasClients) {
      // Antes do layout: a chave já nasce na página certa, sem passar pela
      // errada.
      horizontal.position.correctPixels(next * _stride);
    }
  }

  @override
  void dispose() {
    _horizontal?.dispose();
    _vertical?.dispose();
    _highlight.dispose();
    _entrance.dispose();
    super.dispose();
  }

  // ── posição ───────────────────────────────────────────────────────────────

  double get _page {
    final horizontal = _horizontal;
    final last = _rounds.phases.length - 1.0;
    if (horizontal == null ||
        !horizontal.hasClients ||
        !horizontal.position.hasPixels) {
      return _lastPage.toDouble().clamp(0, math.max(0, last));
    }
    final page = horizontal.position.pixels / _stride;
    final nearest = page.roundToDouble();
    // Resto de ponto flutuante não pode parecer "no meio do caminho".
    return ((page - nearest).abs() < 0.0005 ? nearest : page).clamp(
      0,
      math.max(0, last),
    );
  }

  double get _verticalPixels {
    final vertical = _vertical;
    if (vertical == null || !vertical.hasClients) return 0;
    return vertical.position.hasPixels ? vertical.position.pixels : 0;
  }

  void _onHorizontal() {
    _syncVertical();
    final page = _page.round();
    if (page != _lastPage) {
      _lastPage = page;
      HapticFeedback.selectionClick();
      // O alvo de leitura de tela e o toque da fatia dependem da página.
      setState(() {});
    }
  }

  void _onVertical() {
    if (!_syncing) _anchors.clear();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (_syncing) return false;
    final isVertical = notification.metrics.axis == Axis.vertical;
    if (notification is ScrollStartNotification) {
      final byFinger = notification.dragDetails != null;
      if (isVertical) {
        if (byFinger) {
          _userScrollsVertically = true;
          _glide = null;
        }
      } else {
        _userScrollsVertically = false;
        if (byFinger) {
          _glide = null;
          if (_anchors.isEmpty) _anchorHere();
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (isVertical) {
        _userScrollsVertically = false;
      } else {
        _glide = null;
      }
    }
    return false;
  }

  void _anchorHere() {
    _anchors.clear();
    final page = _page;
    final nearest = page.round();
    if ((page - nearest).abs() < 0.15) {
      _anchors[nearest] = _verticalPixels;
    } else {
      // Agarrou no meio da troca de fase: as duas vizinhas partem daqui, para o
      // conteúdo não pular sob o dedo.
      _anchors[page.floor()] = _verticalPixels;
      _anchors[page.ceil()] = _verticalPixels;
    }
  }

  /// Leva a rolagem vertical junto com a troca de fase: o par que estava à
  /// vista continua à vista quando a lista encolhe pela metade.
  void _syncVertical() {
    final vertical = _vertical;
    final scene = _scene;
    if (vertical == null || !vertical.hasClients || scene == null) return;
    if (_userScrollsVertically) {
      _anchors.clear();
      return;
    }
    final page = _page;
    final double target;
    if (_glide case final glide?) {
      final span = glide.page - glide.fromPage;
      final t =
          span == 0 ? 1.0 : ((page - glide.fromPage) / span).clamp(0.0, 1.0);
      target = lerpDouble(glide.fromOffset, glide.offset, t)!;
    } else {
      if (_anchors.isEmpty) _anchorHere();
      target = lerpDouble(
        _offsetFor(page.floor(), scene),
        _offsetFor(page.ceil(), scene),
        page - page.floor(),
      )!;
    }
    final clamped = target.clamp(0.0, vertical.position.maxScrollExtent);
    if ((clamped - vertical.position.pixels).abs() < 0.01) return;
    _syncing = true;
    vertical.jumpTo(clamped);
    _syncing = false;
  }

  double _offsetFor(int page, _Scene scene) {
    final known = _anchors[page];
    if (known != null) return known.clamp(0.0, scene.maxScroll(page));
    final from = _anchors.keys.reduce(
      (a, b) => (a - page).abs() <= (b - page).abs() ? a : b,
    );
    final step = page > from ? 1 : -1;
    var offset = _anchors[from]!;
    for (var p = from; p != page; p += step) {
      offset = scene.mapScroll(offset, from: p, to: p + step);
    }
    return _anchors[page] = offset;
  }

  // ── navegação ─────────────────────────────────────────────────────────────

  void _goTo(int page, {double offset = 0}) {
    final horizontal = _horizontal;
    final vertical = _vertical;
    if (horizontal == null || !horizontal.hasClients || vertical == null) {
      return;
    }
    _anchors.clear();
    _userScrollsVertically = false;
    final still = MediaQuery.disableAnimationsOf(context);
    if (page == _page) {
      _glide = null;
      if (still) {
        vertical.jumpTo(offset);
      } else {
        vertical.animateTo(offset, duration: _pageDuration, curve: _pageCurve);
      }
      return;
    }
    _glide = (
      fromPage: _page,
      fromOffset: _verticalPixels,
      page: page,
      offset: offset,
    );
    if (still) {
      horizontal.jumpTo(page * _stride);
    } else {
      horizontal.animateTo(
        page * _stride,
        duration: _pageDuration,
        curve: _pageCurve,
      );
    }
  }

  void _selectPhase(int page) {
    if (page != _lastPage) HapticFeedback.selectionClick();
    _goTo(page);
  }

  /// Mostra a outra chave. Numa fase comum às duas (semifinais, decisão) fica
  /// nela; de uma rodada, que não tem equivalente do outro lado, vai para onde
  /// a outra chave está.
  void _showTrack(BracketTrack track, {String? focusMatchId}) {
    if (track == _track) return;
    final current = _rounds.phases[_lastPage];
    final next = widget.rounds.tracks[track]!;
    var page = focusMatchId == null
        ? current.track == null
            ? next.phases.indexWhere((p) => p.key == current.key)
            : -1
        : next.phaseIndexOfMatch(focusMatchId) ?? -1;
    if (page < 0) page = next.initialPhaseIndex;

    HapticFeedback.selectionClick();
    // As duas sequências têm tamanhos diferentes: rolagens novas já nascem no
    // lugar certo. As antigas ainda estão presas aos widgets deste quadro.
    final horizontal = _horizontal;
    final vertical = _vertical;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      horizontal?.dispose();
      vertical?.dispose();
    });
    setState(() {
      _track = track;
      _lastPage = page.clamp(0, next.phases.length - 1);
      _openingFocus = focusMatchId;
      _horizontal = null;
      _vertical = null;
      _anchors.clear();
      _glide = null;
      _userScrollsVertically = false;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward(from: 0);
    }
  }

  void _focusMatch(String matchId) {
    if (_rounds.phaseIndexOfMatch(matchId) == null) {
      final track = widget.rounds.trackOfMatch(matchId);
      if (track == null) return;
      _showTrack(track, focusMatchId: matchId);
      _flash(matchId);
      return;
    }
    final scene = _scene;
    final page = _rounds.phaseIndexOfMatch(matchId);
    if (page == null || scene == null) return;
    _goTo(page, offset: scene.scrollToMatch(matchId, page));
    _flash(matchId);
  }

  void _flash(String matchId) {
    setState(() => _highlightedId = matchId);
    _highlight.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _highlightedId = null);
    });
  }

  void _tapMatch(String matchId, int page) {
    // Card da fatia: o toque traz a fase para o centro, como numa galeria. O
    // detalhe abre quando o jogo já está inteiro na tela — na tela larga, isso
    // vale para qualquer fase inteira à vista, não só a em foco.
    final scene = _scene;
    if (scene != null && !scene.isWhole(page, _page)) {
      _goTo(page, offset: scene.scrollToMatch(matchId, page));
      return;
    }
    widget.onOpenMatch(matchId);
  }

  // ── construção ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_rounds.isEmpty) return const _EmptyBracket();

    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final railBottom = math.max(safeBottom, 12.0) + widget.bottomPadding;
    final railHeight = BracketRoundsRail.heightFor(
      MediaQuery.textScalerOf(context),
    );

    final surface = LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        final scene = _scene = _buildScene(
          context,
          viewport,
          chrome: railBottom + railHeight + 12,
        );
        _attachControllers(scene);
        final colors = context.themeColors;
        final motion = Listenable.merge([_horizontal, _vertical]);
        final athletePhase = _athletePhase();

        return Stack(
          fit: StackFit.expand,
          children: [
            if (_rounds.phases.last.kind == BracketRoundsPhaseKind.finals)
              _FinalsGlow(
                position: _horizontal!,
                amount: _finalsAmount,
                column: () => scene.lastColumnOnScreen(_page),
              ),
            NotificationListener<ScrollNotification>(
              onNotification: _onScrollNotification,
              child: FadeTransition(
                opacity: _entrance.drive(CurveTween(curve: Curves.easeOut)),
                child: SingleChildScrollView(
                  key: ValueKey('bracket-surface-${_track?.name}'),
                  controller: _vertical,
                  child: SingleChildScrollView(
                    controller: _horizontal,
                    scrollDirection: Axis.horizontal,
                    physics: BracketRoundsPagePhysics(stride: () => _stride),
                    child: ListenableBuilder(
                      listenable: _horizontal!,
                      builder: (context, _) => _buildCanvas(context, scene),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: railBottom + railHeight + 56,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.canvas.withValues(alpha: 0),
                        colors.canvas.withValues(alpha: 0.88),
                        colors.canvas,
                      ],
                      stops: const [0, 0.5, 1],
                    ),
                  ),
                ),
              ),
            ),
            if (_rounds.athleteMatchId case final id?)
              if (athletePhase != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: scene.chrome + _fabHeight + _fabFade,
                  child: ListenableBuilder(
                    listenable: motion,
                    builder: (context, _) => _MyMatchCover(
                      isVisible: _wayTo(id, scene) != null,
                      fade: _fabFade,
                    ),
                  ),
                ),
            Positioned(
              left: 12,
              right: 12,
              bottom: railBottom,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxRail),
                  child: Row(
                    children: [
                      // Chave de uma fase só: não há para onde ir.
                      if (_rounds.phases.length == 1)
                        const Spacer()
                      else
                        Expanded(
                          child: BracketRoundsRail(
                            phases: _rounds.phases,
                            position: _horizontal!,
                            page: () => _page,
                            onSelect: _selectPhase,
                          ),
                        ),
                      if (widget.onOpenInteractiveBracket case final open?) ...[
                        const SizedBox(width: 8),
                        _InteractiveBracketButton(onTap: open),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (_rounds.athleteMatchId case final id?)
              if (athletePhase != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: railBottom + railHeight + 12,
                  child: Center(
                    child: ListenableBuilder(
                      listenable: motion,
                      builder: (context, _) => _MyMatchButton(
                        phaseLabel: athletePhase.standaloneLabel,
                        icon: _wayTo(id, scene),
                        minHeight: _fabHeight,
                        onTap: () => _focusMatch(id),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
    if (!widget.rounds.hasTracks) return surface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BracketRoundsTrackTabs(
          rounds: widget.rounds,
          selected: _track,
          onSelect: _showTrack,
        ),
        Expanded(child: surface),
      ],
    );
  }

  /// As sequências da categoria, com a que está em cena na frente.
  Iterable<BracketRounds> get _sequences sync* {
    final current = _rounds;
    yield current;
    yield* widget.rounds.tracks.values.where((s) => !identical(s, current));
  }

  /// Fase do jogo do atleta, nesta chave ou na outra.
  BracketRoundsPhase? _athletePhase() {
    final id = _rounds.athleteMatchId;
    if (id == null) return null;
    for (final sequence in _sequences) {
      if (sequence.phaseIndexOfMatch(id) case final phase?) {
        return sequence.phases[phase];
      }
    }
    return null;
  }

  /// Quanto da página de decisão está em cena (0 a 1).
  double _finalsAmount() =>
      (1 - (_rounds.phases.length - 1 - _page).abs()).clamp(0.0, 1.0);

  void _attachControllers(_Scene scene) {
    final stride = scene.stride;
    if (_horizontal == null) {
      _stride = stride;
      // Sem jogo pedido, o do atleta; sem ele nesta fase, o que está em quadra:
      // foi por causa dele que a chave abriu aqui.
      final athleteMatch = _rounds.athleteMatchId;
      final focus = _openingFocus ??
          (athleteMatch != null &&
                  _rounds.phaseIndexOfMatch(athleteMatch) == _lastPage
              ? athleteMatch
              : _rounds.phases[_lastPage].matches
                  .where((m) => m.isInProgress)
                  .firstOrNull
                  ?.id);
      final hasFocus =
          focus != null && _rounds.phaseIndexOfMatch(focus) == _lastPage;
      _horizontal = ScrollController(initialScrollOffset: _lastPage * stride)
        ..addListener(_onHorizontal);
      _vertical = ScrollController(
        initialScrollOffset: hasFocus
            ? scene.scrollToMatch(
                focus,
                _lastPage,
                // O próprio jogo já à vista não justifica abrir rolado.
                onlyIfHidden: _openingFocus == null,
              )
            : 0,
      )..addListener(_onVertical);
      return;
    }
    if (stride != _stride) {
      final page = _page;
      _stride = stride;
      if (_horizontal!.hasClients) {
        _horizontal!.position.correctPixels(page * stride);
      }
    }
  }

  /// Ícone do caminho até a partida do atleta: a seta do lado em que ela está
  /// ou, na outra chave, o de troca. `null` com ela em foco.
  IconData? _wayTo(String matchId, _Scene scene) {
    final phase = _rounds.phaseIndexOfMatch(matchId);
    if (phase == null) return Icons.swap_horiz_rounded;
    return switch (_directionOf(matchId, phase, scene)) {
      AxisDirection.left => Icons.arrow_back_rounded,
      AxisDirection.right => Icons.arrow_forward_rounded,
      AxisDirection.up => Icons.arrow_upward_rounded,
      AxisDirection.down => Icons.arrow_downward_rounded,
      null => null,
    };
  }

  /// `null` com a partida do atleta em foco; senão, para que lado ela está.
  AxisDirection? _directionOf(String matchId, int phase, _Scene scene) {
    if (!scene.isWhole(phase, _page)) {
      return phase < scene.cameraOf(_page).round()
          ? AxisDirection.left
          : AxisDirection.right;
    }
    if (_glide != null) return null;
    return scene.hiddenSide(matchId, phase, _verticalPixels, page: _page);
  }

  _Scene _buildScene(
    BuildContext context,
    Size viewport, {
    required double chrome,
  }) {
    final phases = _rounds.phases;
    final fitting = (viewport.width - _sidePadding * 2 + _columnGap) ~/
        (_minWideColumn + _columnGap);
    final columnWidth = math.min(
      _maxColumn,
      fitting < 2
          ? viewport.width - _sidePadding - _columnGap - _peek
          : (viewport.width - _sidePadding * 2 + _columnGap) / fitting -
              _columnGap,
    );
    final stride = columnWidth + _columnGap;
    final whole = math.max(1, fitting);
    final metrics = BracketRoundsMetrics(
      scaler: MediaQuery.textScalerOf(context),
      columnWidth: columnWidth,
    );
    final cards = _resolveCards();
    final path = _athletePath(cards);
    final poolLead = metrics.line(15, 1.3) + 22;

    final columns = <_Column>[];
    for (var p = 0; p < phases.length; p++) {
      final phase = phases[p];
      final headers = <int, String>{};
      if (phase.kind == BracketRoundsPhaseKind.groups) {
        var index = 0;
        for (final pool in phase.pools) {
          if (pool.matches.isEmpty) continue;
          headers[index] = pool.poolLabel;
          index += pool.matches.length;
        }
      }
      final entries = [
        for (var i = 0; i < phase.matches.length; i++)
          _entryFor(p, i, cards, path, metrics),
      ];
      columns.add(
        _Column(
          phase: phase,
          entries: entries,
          headers: headers,
          spec: BracketRoundsColumnSpec(
            restHeights: [
              for (final e in entries)
                metrics.heightOf(e.rest) +
                    (e.isDecision ? 14 : BracketRoundsMetrics.cardGap),
            ],
            peekHeights: [
              for (final e in entries)
                metrics.heightOf(e.peek ?? e.rest) +
                    (e.isDecision ? 14 : BracketRoundsMetrics.cardGap),
            ],
            leads: [
              for (var i = 0; i < entries.length; i++)
                // O primeiro grupo cola no título; os outros respiram.
                headers.containsKey(i) ? poolLead - (i == 0 ? 12 : 0) : 0,
            ],
            advance: phase.advanceIndex,
          ),
        ),
      );
    }

    return _Scene(
      viewport: viewport,
      columnWidth: columnWidth,
      stride: stride,
      wholeColumns: whole,
      visibleColumns: ((viewport.width - _sidePadding) / stride).ceil(),
      lastColumnWidth: whole > 1
          ? columnWidth
          : math.min(_maxLastColumn, viewport.width - _sidePadding * 2),
      titleHeight:
          _titleTop + metrics.line(28, 1.2) + metrics.line(13, 1.4) + 20,
      chrome: chrome,
      fabReserve: _rounds.athleteMatchId == null ? 0 : _fabHeight + _fabFade,
      metrics: metrics,
      columns: columns,
      rests: computeBracketRoundsRests([for (final c in columns) c.spec]),
      path: path,
    );
  }

  Set<TournamentMatch> get _allMatches => {
        for (final sequence in _sequences)
          for (final phase in sequence.phases) ...phase.matches,
      };

  Map<String, BracketRoundsCardDataSource> _resolveCards() {
    final reference = widget.now();
    return {
      // As duas chaves: quem alimenta um jogo daqui pode vir da outra.
      for (final match in _allMatches)
        match.id: () {
          final viewModel = _viewModelOf(match);
          return (
            viewModel: viewModel,
            row: buildTournamentMatchRow(
              viewModel: viewModel,
              athleteTeamIds: widget.athleteTeamIds,
              reference: reference,
            ),
          );
        }(),
    };
  }

  /// O card enriquecido pode chegar um instante depois da partida: até lá, o
  /// rótulo do próprio doc.
  TournamentMatchCardViewModel _viewModelOf(TournamentMatch match) {
    final card = widget.cardsById[match.id];
    if (card != null) return card;
    TournamentMatchCardTeamViewModel team(String? description) {
      final name = description?.trim() ?? '';
      return TournamentMatchCardTeamViewModel(
        displayName: name.isEmpty ? 'A definir' : name,
        players: const [],
      );
    }

    return TournamentMatchCardViewModel(
      match: match,
      teamA: team(match.teamADescription),
      teamB: team(match.teamBDescription),
    );
  }

  /// Jogos que o atleta ainda alcança vencendo, a partir da partida dele.
  Set<String> _athletePath(Map<String, BracketRoundsCardDataSource> cards) {
    final id = _rounds.athleteMatchId;
    // Pela chave dele: nas semifinais e na decisão, comuns às duas, o caminho
    // aparece igual visto da outra.
    final home = id == null
        ? null
        : _sequences.where((s) => s.phaseIndexOfMatch(id) != null).firstOrNull;
    if (id == null || home == null) return const {};
    final start = home.phaseIndexOfMatch(id)!;
    final row = cards[id]!.row;
    if (row.state == TournamentMatchRowState.canceled) return const {};
    final mine = row.sideA.mine ? row.sideA : row.sideB;
    if (mine.lost) return const {};
    final path = <String>{};
    var index = home.phases[start].matches.indexWhere((m) => m.id == id);
    for (var p = start; p + 1 < home.phases.length; p++) {
      final next = home.phases[p].advanceIndex[index];
      final matches = home.phases[p + 1].matches;
      if (next == null || next < 0 || next >= matches.length) break;
      path.add(matches[next].id);
      index = next;
    }
    return path;
  }

  _Entry _entryFor(
    int p,
    int i,
    Map<String, BracketRoundsCardDataSource> cards,
    Set<String> path,
    BracketRoundsMetrics metrics,
  ) {
    final phase = _rounds.phases[p];
    final match = phase.matches[i];
    final (:viewModel, :row) = cards[match.id]!;
    final feederA = _feederOf(match, isA: true);
    final feederB = _feederOf(match, isA: false);
    final isFinal = phase.kind == BracketRoundsPhaseKind.finals &&
        row.stage == TournamentMatchRowStage.grandFinal;

    String? sub(TournamentMatchRowSide side, TournamentMatch? feeder) {
      if (!side.tbd) return 'Vaga garantida';
      if (feeder == null) return null;
      return isFinal
          ? _whenAndWhere(
              cards[feeder.id]!,
              _rounds.phases[p - 1].shortLabel,
              courtBreak: '\n',
            )
          : _candidates(cards[feeder.id]!);
    }

    bool isOnPath(TournamentMatch? feeder) =>
        feeder != null &&
        path.contains(match.id) &&
        (path.contains(feeder.id) || feeder.id == _rounds.athleteMatchId);

    BracketRoundsCardData data(BracketRoundsCardKind kind) =>
        BracketRoundsCardData(
          viewModel: viewModel,
          row: row,
          kind: kind,
          isProjected: path.contains(match.id) && !row.isMine,
          subA: sub(row.sideA, feederA),
          subB: sub(row.sideB, feederB),
          projectedA: isOnPath(feederA),
          projectedB: isOnPath(feederB),
          feederA: feederA?.matchNumber ?? 0,
          feederB: feederB?.matchNumber ?? 0,
        );

    if (isFinal) {
      return _Entry(match, data(BracketRoundsCardKind.finalMatch));
    }
    if (row.stage == TournamentMatchRowStage.thirdPlace) {
      return _Entry(match, data(BracketRoundsCardKind.thirdPlace));
    }

    final isShort = phase.kind == BracketRoundsPhaseKind.knockout &&
        phase.matches.length <= 2;
    final hasOpenSlot = (row.sideA.tbd && feederA != null) ||
        (row.sideB.tbd && feederB != null);
    final kind =
        row.state == TournamentMatchRowState.done && phase.matches.length > 4
            ? BracketRoundsCardKind.dense
            : isShort && hasOpenSlot
                ? BracketRoundsCardKind.roomy
                : BracketRoundsCardKind.standard;

    final isHero = match.id == _rounds.athleteMatchId &&
        row.isMine &&
        row.state != TournamentMatchRowState.done &&
        row.state != TournamentMatchRowState.canceled;
    return isHero
        ? _Entry(match, data(BracketRoundsCardKind.hero), peek: data(kind))
        : _Entry(match, data(kind));
  }

  /// Jogo que preenche o lado A ou B de uma partida: o da fase anterior, nesta
  /// chave ou na outra, ou aquele cujo PERDEDOR desce para cá.
  TournamentMatch? _feederOf(TournamentMatch match, {required bool isA}) {
    for (final sequence in _sequences) {
      final p = sequence.phaseIndexOfMatch(match.id);
      if (p == null || p == 0) continue;
      final index = sequence.phases[p].matches.indexWhere(
        (m) => m.id == match.id,
      );
      final feeder = _winnerFeeder(sequence.phases[p - 1], index, isA: isA);
      if (feeder != null) return feeder;
    }
    if (!widget.rounds.hasTracks || match.matchNumber <= 0) return null;
    final slot = isA ? 'A' : 'B';
    for (final m in _allMatches) {
      // O vencedor também entra aqui: a prévia da planta de 25 alimenta um jogo
      // da própria rodada, e não há fase anterior em que procurar.
      final feeds = (m.winnerAdvanceMatchNumber == match.matchNumber &&
              m.winnerAdvanceSlot?.trim().toUpperCase() == slot) ||
          (m.loserAdvanceMatchNumber == match.matchNumber &&
              m.loserAdvanceSlot?.trim().toUpperCase() == slot);
      if (feeds) {
        return m;
      }
    }
    return null;
  }

  TournamentMatch? _winnerFeeder(
    BracketRoundsPhase previous,
    int index, {
    required bool isA,
  }) {
    final feeders = [
      for (var i = 0; i < previous.matches.length; i++)
        if (previous.advanceIndex[i] == index) previous.matches[i],
    ];
    final slot = isA ? 'A' : 'B';
    for (final feeder in feeders) {
      if (feeder.winnerAdvanceSlot?.trim().toUpperCase() == slot) return feeder;
    }
    // Chave sem o slot gravado: a ordem dos alimentadores é a dos lados.
    if (feeders.length == 2 &&
        feeders.every((f) => (f.winnerAdvanceSlot ?? '').trim().isEmpty)) {
      return feeders[isA ? 0 : 1];
    }
    return null;
  }

  /// "Você ou Rocha / Vidal" — quem ainda disputa a vaga.
  String _candidates(BracketRoundsCardDataSource feeder) {
    final row = feeder.row;
    if (row.sideA.tbd || row.sideB.tbd) return _whenAndWhere(feeder, '');
    final names = [
      for (final side in [row.sideA, row.sideB])
        if (side.mine) 'você' else side.name,
    ];
    // "Você" sempre na frente, que é quem o atleta procura.
    if (row.sideB.mine) names.insert(0, names.removeLast());
    final text = names.join(' ou ');
    return text[0].toUpperCase() + text.substring(1);
  }

  /// "Semi · 13:00 · Quadra 1".
  String _whenAndWhere(
    BracketRoundsCardDataSource feeder,
    String phase, {
    String courtBreak = ' · ',
  }) {
    final row = feeder.row;
    final court = matchCourtLabelForCard(feeder.viewModel.match);
    final when = [if (phase.isNotEmpty) phase, row.stateLabel].join(' · ');
    return court.isEmpty ? when : '$when$courtBreak$court';
  }

  Widget _buildCanvas(BuildContext context, _Scene scene) {
    final colors = context.themeColors;
    final page = _page;
    final camera = scene.cameraOf(page);
    final floor = camera.floor();
    final t = camera - floor;
    final columns = scene.columns;
    final last = columns.length - 1;

    final slots = <int, List<BracketRoundsSlot>>{
      for (var p = math.max(0, floor - 1);
          p <= math.min(last, floor + scene.visibleColumns);
          p++)
        p: scene.slotsAt(p, floor, t),
    };

    double heightAt(int p, int i) {
      final entry = columns[p].entries[i];
      final rest = scene.metrics.heightOf(entry.rest);
      // Só cresce ao CHEGAR; quando a fase fica para trás, o destaque recua
      // inteiro, em escala, como os vizinhos.
      if (entry.peek case final peek? when camera < p) {
        return lerpDouble(
          scene.metrics.heightOf(peek),
          rest,
          (1 - (p - camera)).clamp(0.0, 1.0),
        )!;
      }
      return rest;
    }

    return SizedBox(
      width: scene.viewport.width + scene.stride * last,
      height: scene.heightAt(page),
      // Nas últimas fases da tela larga a rolagem segue contando as páginas,
      // mas a chave fica parada: só o foco anda.
      child: Transform.translate(
        offset: Offset((page - camera) * scene.stride, 0),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: BracketRoundsConnectorsPainter(
                    junctions: [
                      for (final p in slots.keys)
                        if (slots[p + 1] case final targets?)
                          ..._junctions(scene, p, slots[p]!, targets),
                    ],
                    color: Color.alphaBlend(
                      colors.onSurface.withValues(alpha: 0.3),
                      colors.canvas,
                    ),
                    athleteColor: colors.brand,
                  ),
                ),
              ),
            ),
            for (final MapEntry(key: p, value: column) in slots.entries) ...[
              Positioned(
                key: ValueKey('title-${columns[p].phase.key}'),
                left: scene.leftOf(p),
                top: _titleTop,
                width: scene.widthOf(p),
                child: _PhaseTitle(
                  phase: columns[p].phase,
                  subtitle: _subtitleOf(columns[p]),
                  focus: (1 - (page - p).abs()).clamp(0.0, 1.0),
                ),
              ),
              for (final MapEntry(key: i, value: label)
                  in columns[p].headers.entries)
                Positioned(
                  key: ValueKey('pool-${columns[p].phase.key}-$i'),
                  left: scene.leftOf(p),
                  width: scene.widthOf(p),
                  top: scene.titleHeight +
                      column[i].top -
                      scene.metrics.line(15, 1.3) -
                      8,
                  child: _PoolHeader(
                    label: label,
                    matches: columns[p].poolMatches(i),
                  ),
                ),
              for (var i = 0; i < column.length; i++)
                _positionedCard(
                  scene,
                  p,
                  i,
                  column[i],
                  height: heightAt(p, i),
                  isCurrent: scene.isWhole(p, page),
                  arrival: (1 - (p - camera)).clamp(0.0, 1.0),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _positionedCard(
    _Scene scene,
    int p,
    int i,
    BracketRoundsSlot slot, {
    required double height,
    required bool isCurrent,
    required double arrival,
  }) {
    final entry = scene.columns[p].entries[i];
    final width = scene.widthOf(p);
    // Fase que ficou para trás: a vaga encolhe mais que o card, então ele recua
    // em escala, preso à borda direita — onde os cotovelos saem.
    final scale = math.min(1.0, (slot.height - 4) / height);

    BracketRoundsCard card(BracketRoundsCardData data) => BracketRoundsCard(
          data: data,
          metrics: scene.metrics,
          phaseLabel: scene.columns[p].phase.spokenLabel,
          now: widget.now,
          onTap: () => _tapMatch(entry.match.id, p),
        );

    Widget child;
    if (entry.peek case final peek? when arrival < 1) {
      // Card compacto na fatia, destaque laranja na página: a troca é rápida e
      // o destaque entra já na escala da altura do momento.
      final reveal = ((arrival - 0.38) / 0.16).clamp(0.0, 1.0);
      final natural = scene.metrics.heightOf(entry.rest);
      Widget layer(double opacity, Widget child) => Opacity(
            opacity: opacity,
            child: IgnorePointer(ignoring: opacity < 0.5, child: child),
          );

      child = ClipRRect(
        borderRadius: BorderRadius.circular(
          lerpDouble(AppRadii.lg, 20, arrival)!,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // O compacto estica com a vaga; por baixo, para o laranja cobri-lo.
            if (reveal < 1) layer(1, card(peek)),
            if (reveal > 0) ...[
              ColoredBox(
                color: context.themeColors.brand.withValues(alpha: reveal),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: (height - natural) / 2,
                height: natural,
                child: layer(
                  reveal,
                  Transform.scale(
                    scale: math.min(1, height / natural),
                    alignment: Alignment.centerLeft,
                    child: card(entry.rest),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    } else {
      child = card(entry.rest);
    }

    return Positioned(
      key: ValueKey('bracket-card-${entry.match.id}'),
      left: scene.leftOf(p),
      width: width,
      top: scene.titleHeight + slot.center - height / 2,
      height: height,
      child: ExcludeSemantics(
        excluding: !isCurrent,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.centerRight,
          child: RepaintBoundary(
            child: _Highlight(
              animation: _highlight,
              active: _highlightedId == entry.match.id,
              radius: entry.rest.kind == BracketRoundsCardKind.finalMatch
                  ? AppRadii.xl
                  : 20,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  List<BracketRoundsJunction> _junctions(
    _Scene scene,
    int p,
    List<BracketRoundsSlot> from,
    List<BracketRoundsSlot> to,
  ) {
    final phase = scene.columns[p].phase;
    final feeders = <int, List<BracketRoundsFeeder>>{};
    for (var i = 0; i < from.length; i++) {
      final target = phase.advanceIndex[i];
      if (target == null || target < 0 || target >= to.length) continue;
      final data = scene.columns[p].entries[i].rest;
      final row = data.row;
      final mine = row.sideA.mine ? row.sideA : row.sideB;
      (feeders[target] ??= []).add(
        BracketRoundsFeeder(
          y: scene.titleHeight + from[i].center,
          decided: data.isDone,
          isAthletePath: scene.path.contains(phase.matches[i].id) ||
              (row.isMine && !mine.lost && !data.isCanceled),
        ),
      );
    }
    return [
      for (final MapEntry(key: target, value: list) in feeders.entries)
        BracketRoundsJunction(
          startX: scene.leftOf(p) + scene.widthOf(p),
          endX: scene.leftOf(p + 1),
          targetY: scene.titleHeight + to[target].center,
          feeders: list,
        ),
    ];
  }

  String _subtitleOf(_Column column) {
    final phase = column.phase;
    final rows = [for (final e in column.entries) e.rest];
    String games(int n) => n == 1 ? '1 jogo' : '$n jogos';

    if (phase.kind == BracketRoundsPhaseKind.finals) {
      final finals = rows.where(
        (r) => r.kind == BracketRoundsCardKind.finalMatch,
      );
      final decided = finals.lastOrNull;
      if (decided != null && decided.isDone) {
        for (final isA in const [true, false]) {
          if (decided.side(isA).won)
            return 'Título de ${decided.side(isA).name}';
        }
      }
      return rows.any((r) => r.kind == BracketRoundsCardKind.thirdPlace)
          ? 'Título e 3º lugar'
          : 'Vale o título';
    }

    final live = rows.where((r) => r.isLive).length;
    final done = rows.where((r) => r.isDone).length;
    final active = rows.where((r) => !r.isCanceled).length;
    if (active > 0 && done == active) {
      return done == 1 ? '1 jogo encerrado' : '${games(done)} encerrados';
    }
    final times = {
      for (final r in rows)
        if (r.hasTime) r.row.stateLabel,
    };
    final waiting = active - live - done;
    final sameTime =
        times.length == 1 && rows.where((r) => r.hasTime).length == waiting;
    if (live == 0 && done == 0) {
      return sameTime
          ? '${games(active)} · ${times.single}'
          : games(phase.matches.length);
    }
    return [
      if (live > 0) '$live ao vivo',
      if (done > 0) done == 1 ? '1 encerrado' : '$done encerrados',
      if (waiting > 0)
        sameTime && times.single.length <= 5
            ? '$waiting às ${times.single}'
            : '$waiting a jogar',
    ].join(' · ');
  }
}

typedef BracketRoundsCardDataSource = ({
  TournamentMatchCardViewModel viewModel,
  TournamentMatchRow row,
});

class _Entry {
  const _Entry(this.match, this.rest, {this.peek});

  final TournamentMatch match;

  /// Card quando a fase é a página atual.
  final BracketRoundsCardData rest;

  /// Card na fatia, quando é outro (o jogo do atleta).
  final BracketRoundsCardData? peek;

  bool get isDecision =>
      rest.kind == BracketRoundsCardKind.finalMatch ||
      rest.kind == BracketRoundsCardKind.thirdPlace ||
      rest.kind == BracketRoundsCardKind.hero && peek == null;
}

class _Column {
  const _Column({
    required this.phase,
    required this.entries,
    required this.headers,
    required this.spec,
  });

  final BracketRoundsPhase phase;
  final List<_Entry> entries;

  /// Nome do grupo, pelo índice da primeira partida dele.
  final Map<int, String> headers;
  final BracketRoundsColumnSpec spec;

  List<TournamentMatch> poolMatches(int start) {
    var end = start + 1;
    while (end < entries.length && !headers.containsKey(end)) {
      end++;
    }
    return [for (var i = start; i < end; i++) entries[i].match];
  }
}

/// Um quadro da chave: medidas da tela + geometria de todas as fases.
class _Scene {
  const _Scene({
    required this.viewport,
    required this.columnWidth,
    required this.lastColumnWidth,
    required this.stride,
    required this.wholeColumns,
    required this.visibleColumns,
    required this.titleHeight,
    required this.chrome,
    required this.fabReserve,
    required this.metrics,
    required this.columns,
    required this.rests,
    required this.path,
  });

  final Size viewport;
  final double columnWidth;

  /// Fases inteiras lado a lado (1 no celular).
  final int wholeColumns;

  /// Contando a que aparece pela metade.
  final int visibleColumns;

  /// A última fase não tem fatia ao lado: ocupa a tela.
  final double lastColumnWidth;
  final double stride;
  final double titleHeight;

  /// Altura coberta pelo trilho, a partir da base.
  final double chrome;
  final double fabReserve;
  final BracketRoundsMetrics metrics;
  final List<_Column> columns;
  final List<BracketRoundsRest> rests;
  final Set<String> path;

  double get _visibleHeight =>
      math.max(1, viewport.height - chrome - fabReserve);

  /// Fase na borda esquerda com o foco em [page]. No celular é a própria; na
  /// tela larga para quando a última fase já está inteira à vista, em vez de
  /// rolar até sobrar vazio à direita.
  double cameraOf(double page) =>
      math.min(page, math.max(0, columns.length - wholeColumns).toDouble());

  int _restOf(int page) => cameraOf(page.toDouble()).round();

  /// A fase [p] está inteira na tela com o foco em [page].
  bool isWhole(int p, double page) {
    final first = cameraOf(page).round();
    return p >= first && p < first + wholeColumns;
  }

  /// Onde a última fase está na tela, em pixels.
  ({double left, double width}) lastColumnOnScreen(double page) => (
        left: leftOf(columns.length - 1) - cameraOf(page) * stride,
        width: lastColumnWidth,
      );

  double leftOf(int p) => _BracketRoundsViewState._sidePadding + stride * p;

  double widthOf(int p) =>
      p == columns.length - 1 ? lastColumnWidth : columnWidth;

  /// Vagas da fase [p] com a tela em [floor] + [t].
  List<BracketRoundsSlot> slotsAt(int p, int floor, double t) {
    if (p < floor || t == 0) return _slotsIn(floor, p);
    final a = _slotsIn(floor, p);
    final b = _slotsIn(floor + 1, p);
    return [
      for (var i = 0; i < a.length; i++) BracketRoundsSlot.lerp(a[i], b[i], t),
    ];
  }

  /// Vagas da fase [p] no repouso [rest].
  List<BracketRoundsSlot> _slotsIn(int rest, int p) => switch (p - rest) {
        < 0 => rests[rest].previous,
        0 => rests[rest].current,
        1 => rests[rest].next,
        final ahead => rests[rest].beyond[ahead - 2],
      };

  double _contentHeight(int rest) {
    var height = rests[rest].height;
    final end = math.min(columns.length, rest + visibleColumns);
    for (var p = rest + 2; p < end; p++) {
      height = math.max(height, _slotsIn(rest, p).lastOrNull?.bottom ?? 0);
    }
    return titleHeight + height + chrome + fabReserve;
  }

  double maxScroll(int page) =>
      math.max(0, _contentHeight(_restOf(page)) - viewport.height);

  /// Durante a troca, a mais alta das duas: a rolagem nunca bate num limite que
  /// ainda está encolhendo.
  double heightAt(double page) {
    final camera = cameraOf(page);
    return math.max(
      viewport.height,
      math.max(_contentHeight(camera.floor()), _contentHeight(camera.ceil())),
    );
  }

  /// Rolagem em [to] que mantém à vista o que estava à vista em [from]. O ponto
  /// de referência desce junto com a rolagem: topo leva ao topo, fim ao fim.
  double mapScroll(double offset, {required int from, required int to}) {
    if (_restOf(from) == _restOf(to)) return offset;
    final maxFrom = maxScroll(from);
    final maxTo = maxScroll(to);
    if (maxFrom <= 0 || maxTo <= 0 || offset <= 0) return 0;
    final y = offset + offset / maxFrom * _visibleHeight - titleHeight;
    final a = rests[from].current;
    final b = to > from ? rests[to].previous : rests[to].next;
    var mapped = y;
    if (y > 0 && a.isNotEmpty) {
      var i = a.indexWhere((slot) => y <= slot.bottom);
      if (i < 0) i = a.length - 1;
      final f = ((y - a[i].top) / a[i].height).clamp(0.0, 1.0);
      mapped = b[i].top + b[i].height * f;
    }
    return ((mapped + titleHeight) / (1 + _visibleHeight / maxTo)).clamp(
      0.0,
      maxTo,
    );
  }

  BracketRoundsSlot? _slotOf(String matchId, int page, {required int rest}) {
    final index = columns[page].entries.indexWhere(
          (e) => e.match.id == matchId,
        );
    return index < 0 ? null : _slotsIn(rest, page)[index];
  }

  double scrollToMatch(
    String matchId,
    int page, {
    bool onlyIfHidden = false,
  }) {
    final slot = _slotOf(matchId, page, rest: _restOf(page));
    if (slot == null) return 0;
    if (titleHeight + slot.bottom <= _visibleHeight) return 0;
    if (onlyIfHidden &&
        hiddenSide(matchId, page, 0, page: page.toDouble()) == null) return 0;
    return (titleHeight + slot.center - _visibleHeight / 2).clamp(
      0.0,
      maxScroll(page),
    );
  }

  /// Para que lado a partida da fase [phase] saiu da área visível, com o foco
  /// em [page]; `null` se está à vista.
  AxisDirection? hiddenSide(
    String matchId,
    int phase,
    double scroll, {
    required double page,
  }) {
    final slot = _slotOf(matchId, phase, rest: cameraOf(page).round());
    if (slot == null) return null;
    final center = titleHeight + slot.center - scroll;
    if (center < 0) return AxisDirection.up;
    if (center > viewport.height - chrome) return AxisDirection.down;
    return null;
  }
}

class _PhaseTitle extends StatelessWidget {
  const _PhaseTitle({
    required this.phase,
    required this.subtitle,
    required this.focus,
  });

  final BracketRoundsPhase phase;
  final String subtitle;
  final double focus;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final active = phase.kind == BracketRoundsPhaseKind.finals
        ? (colors.isDark ? const Color(0xFFFFE9A8) : colors.pending)
        : colors.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              phase.label,
              maxLines: 1,
              softWrap: false,
              style: AppTypography.soraRegular(
                fontSize: 28,
                height: 1.2,
                letterSpacing: -0.8,
                fontWeight: FontWeight.w800,
                color: Color.lerp(colors.onSurfaceMuted, active, focus),
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 13,
            height: 1.4,
            fontWeight: FontWeight.w400,
            color: colors.onSurfaceMuted,
          ),
        ),
      ],
    );
  }
}

class _PoolHeader extends StatelessWidget {
  const _PoolHeader({required this.label, required this.matches});

  final String label;
  final List<TournamentMatch> matches;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final done = matches.where((m) => m.isCompleted).length;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 15,
              height: 1.3,
              letterSpacing: -0.2,
              color: colors.onSurface,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$done de ${matches.length} jogos',
          style: AppTypography.soraRegular(
            fontSize: 12,
            height: 1.3,
            fontWeight: FontWeight.w400,
            color: colors.onSurfaceMuted,
          ),
        ),
      ],
    );
  }
}

/// Anel que aparece em volta do jogo procurado e some sozinho.
class _Highlight extends StatelessWidget {
  const _Highlight({
    required this.animation,
    required this.active,
    required this.radius,
    required this.child,
  });

  final Animation<double> animation;
  final bool active;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = context.themeColors.onSurface;
    final still = MediaQuery.disableAnimationsOf(context);
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        child,
        if (active)
          Positioned(
            key: const ValueKey('bracket-focus-ring'),
            left: -4,
            right: -4,
            top: -4,
            bottom: -4,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final v = animation.value;
                  // Dois pulsos e uma saída suave.
                  final strength = still
                      ? 1.0
                      : v > 0.8
                          ? (1 - v) / 0.2
                          : 0.55 + 0.45 * math.cos(v / 0.8 * 4 * math.pi);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      border: Border.all(
                        color: color.withValues(
                          alpha: strength.clamp(0.0, 1.0),
                        ),
                        width: 2.5,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// Luz dourada atrás da página de decisão. Chega junto com a coluna da final e
/// se apaga antes de cada borda: a view não sabe o que a página põe em volta, e
/// luz cortada na borda vira emenda.
class _FinalsGlow extends StatelessWidget {
  const _FinalsGlow({
    required this.position,
    required this.amount,
    required this.column,
  });

  final Listenable position;
  final ValueGetter<double> amount;
  final ValueGetter<({double left, double width})> column;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          painter: _FinalsGlowPainter(
            position: position,
            amount: amount,
            column: column,
          ),
        ),
      );
}

class _FinalsGlowPainter extends CustomPainter {
  _FinalsGlowPainter({
    required this.position,
    required this.amount,
    required this.column,
  }) : super(repaint: position);

  final Listenable position;
  final ValueGetter<double> amount;
  final ValueGetter<({double left, double width})> column;

  static const _topFade = 150.0;
  static const _sideFade = 140.0;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = amount();
    if (strength <= 0 || size.isEmpty) return;
    final rect = Offset.zero & size;
    final (:left, :width) = column();

    canvas.saveLayer(rect, Paint());
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            kMatchCardGold.withValues(alpha: 0.26 * strength),
            kMatchCardGold.withValues(alpha: 0.09 * strength),
            kMatchCardGold.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(
          Rect.fromCircle(
            center: Offset(left + width / 2, size.height * 0.34),
            radius: width * 0.95,
          ),
        ),
    );
    _fadeEdges(canvas, rect, Axis.vertical, _topFade / size.height);
    _fadeEdges(canvas, rect, Axis.horizontal, _sideFade / size.width);
    canvas.restore();
  }

  void _fadeEdges(Canvas canvas, Rect rect, Axis axis, double fade) {
    final edge = fade.clamp(0.0, 0.5);
    const solid = AppColors.black;
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: axis == Axis.vertical
              ? Alignment.topCenter
              : Alignment.centerLeft,
          end: axis == Axis.vertical
              ? Alignment.bottomCenter
              : Alignment.centerRight,
          // O degrau do meio amacia a saída do zero; em linha reta o olho
          // ainda acha onde a luz começa.
          colors: [
            solid.withValues(alpha: 0),
            solid.withValues(alpha: 0.3),
            solid,
            solid,
            solid.withValues(alpha: 0.3),
            solid.withValues(alpha: 0),
          ],
          stops: [0, edge * 0.5, edge, 1 - edge, 1 - edge * 0.5, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_FinalsGlowPainter oldDelegate) => true;
}

/// Fundo do atalho: opaco do topo dele para baixo, para nenhum texto aparecer
/// pela metade ao lado. Some junto com o atalho.
class _MyMatchCover extends StatelessWidget {
  const _MyMatchCover({required this.isVisible, required this.fade});

  final bool isVisible;
  final double fade;

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: isVisible ? 1 : 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [canvas.withValues(alpha: 0), canvas],
                ),
              ),
              child: SizedBox(height: fade),
            ),
            Expanded(child: ColoredBox(color: canvas)),
          ],
        ),
      ),
    );
  }
}

class _MyMatchButton extends StatefulWidget {
  const _MyMatchButton({
    required this.phaseLabel,
    required this.icon,
    required this.minHeight,
    required this.onTap,
  });

  final String phaseLabel;

  /// `null` esconde o atalho.
  final IconData? icon;
  final double minHeight;
  final VoidCallback onTap;

  @override
  State<_MyMatchButton> createState() => _MyMatchButtonState();
}

class _MyMatchButtonState extends State<_MyMatchButton> {
  /// Enquanto some, a seta continua apontando para onde apontava.
  IconData _shown = Icons.arrow_forward_rounded;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final visible = widget.icon != null;
    _shown = widget.icon ?? _shown;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final arrow = Icon(
      _shown,
      size: 19,
      color: colors.black,
    );

    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, 0.4),
          duration: duration,
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            key: const ValueKey('bracket-my-match'),
            opacity: visible ? 1 : 0,
            duration: duration,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: AppRadii.pillAll,
                boxShadow: [
                  BoxShadow(
                    color: colors.black.withValues(
                      alpha: colors.isDark ? 0.6 : 0.2,
                    ),
                    // Curta: o trilho fica logo abaixo e não pode escurecer.
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: colors.brand,
                borderRadius: AppRadii.pillAll,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onTap,
                  child: Container(
                    constraints: BoxConstraints(minHeight: widget.minHeight),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        arrow,
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Meu jogo · ${widget.phaseLabel}',
                              maxLines: 1,
                              style: AppTypography.soraRegular(
                                fontSize: 14,
                                color: colors.black,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Acesso discreto à árvore interativa, ao lado do trilho.
class _InteractiveBracketButton extends StatelessWidget {
  const _InteractiveBracketButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Tooltip(
      message: 'Ver árvore interativa',
      child: Material(
        color: colors.surfaceSheet,
        shape: CircleBorder(
          side: BorderSide(color: colors.onSurface.withValues(alpha: 0.1)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('bracket-open-interactive'),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 52,
            child: Icon(
              Icons.account_tree_outlined,
              size: 22,
              color: colors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyBracket extends StatelessWidget {
  const _EmptyBracket();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: const AppEmptyView(
            icon: Icons.account_tree_outlined,
            title: 'A chave ainda não saiu',
            subtitle: 'Quando a organização publicar os jogos desta categoria, '
                'eles aparecem aqui, fase por fase.',
          ),
        ),
      ),
    );
  }
}
