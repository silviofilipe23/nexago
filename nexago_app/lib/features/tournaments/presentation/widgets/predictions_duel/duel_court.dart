import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import 'duel_athlete_names.dart';
import 'duel_athlete_spots.dart';
import 'duel_court_ball.dart';
import 'duel_court_compact_side.dart';
import 'duel_court_geometry.dart';
import 'duel_court_labels.dart';
import 'duel_court_motion.dart';
import 'duel_court_scene.dart';
import 'duel_court_side.dart';

/// Uma quadra do Duelo: os dois lados, a rede, a bola e, na final, o rodapé
/// dourado. Ocupa o espaço que receber.
class DuelCourt extends StatefulWidget {
  const DuelCourt({
    super.key,
    required this.game,
    required this.sport,
    this.onPick,
    this.onLockedTap,
    this.showHint = false,
  });

  final PredictionDuelGame game;

  /// `tournaments/{id}.sport`: decide o desenho da bola.
  final String sport;

  /// Tocar num lado ou soltar a bola nele. Nulo em jogo travado.
  final ValueChanged<PredictionDuelSide>? onPick;

  /// Toque num lado de jogo travado.
  final VoidCallback? onLockedTap;

  /// Nenhum palpite dado ainda: a bola chama o toque.
  final bool showHint;

  @override
  State<DuelCourt> createState() => _DuelCourtState();
}

class _DuelCourtState extends State<DuelCourt> with TickerProviderStateMixin {
  /// Nome menor que isto sob o disco não se lê: a quadra vira compacta.
  static const double _smallestName = 11;
  static const double _labelDrop = 32;
  static const double _heldScale = 1.12;

  /// Soltar a bola a menos disto do meio da rede cancela.
  static const double _netTolerance = 44;

  /// A dica espera, sobe e desce duas vezes, e para.
  static const Duration _hintTime = Duration(milliseconds: 3900);
  static const double _hintDelay = 900 / 3900;
  static const int _hintLoops = 2;
  static const double _hintReach = 30;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: DuelCourtMotion.ball,
    value: 1,
  );
  late final AnimationController _hint = AnimationController(
    vsync: this,
    duration: _hintTime,
  );

  /// Onde a bola está na mão de quem puxa. Nulo quando ela está solta.
  final ValueNotifier<Offset?> _held = ValueNotifier(null);

  /// De onde a bola parte ao se acomodar e onde ela apareceu por último.
  Offset? _settleFrom;
  Offset _ballAt = Offset.zero;
  bool _isHolding = false;
  PredictionDuelSide? _preview;
  PredictionDuelSide? _pressed;
  bool _isStill = false;

  bool get _canPick => widget.game.isOpen && widget.onPick != null;

  Duration _time(Duration duration) => _isStill ? Duration.zero : duration;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isStill = MediaQuery.disableAnimationsOf(context);
    if (_isStill) _settle.value = 1;
    _syncHint();
  }

  @override
  void didUpdateWidget(DuelCourt old) {
    super.didUpdateWidget(old);
    final isSameGame = old.game.matchId == widget.game.matchId;
    if (!isSameGame || !_canPick) _dropBall();
    if (!isSameGame) {
      _settle.value = 1;
      _hint.value = 0;
      _pressed = null;
    } else if (old.game.pick != widget.game.pick && !_isHolding) {
      _settleBall();
    }
    _syncHint();
  }

  @override
  void dispose() {
    _settle.dispose();
    _hint.dispose();
    _held.dispose();
    super.dispose();
  }

  void _syncHint() {
    final isWanted =
        widget.showHint &&
        _canPick &&
        widget.game.pick == null &&
        !_isHolding &&
        !_isStill;
    if (!isWanted) {
      if (_hint.value != 0) _hint.value = 0;
    } else if (_hint.isDismissed) {
      _hint.forward();
    }
  }

  void _dropBall() {
    _isHolding = false;
    _preview = null;
    _held.value = null;
  }

  void _settleBall() {
    _settleFrom = _ballAt;
    if (_isStill) {
      _settle.value = 1;
    } else {
      _settle.forward(from: 0);
    }
  }

  void _pick(PredictionDuelSide side) {
    if (!_canPick || widget.game.pick == side) return;
    HapticFeedback.selectionClick();
    widget.onPick!(side);
  }

  void _onTapSide(PredictionDuelSide side) {
    if (widget.game.isLive) {
      widget.onLockedTap?.call();
    } else {
      _pick(side);
    }
  }

  void _onGrab() {
    final from = _ballAt;
    _hint.value = 0;
    _held.value = from;
    setState(() => _isHolding = true);
  }

  void _onPull(Offset delta, DuelCourtGeometry geometry) {
    final from = _held.value;
    if (from == null) return;
    final to = _insideCourt(from + delta, geometry);
    _held.value = to;
    final preview = geometry.sideUnder(to.dy, tolerance: _netTolerance);
    if (preview != _preview) setState(() => _preview = preview);
  }

  void _onLetGo({required bool isCancelled}) {
    if (!_isHolding) return;
    final target = isCancelled ? null : _preview;
    setState(_dropBall);
    _settleBall();
    if (target != null) _pick(target);
  }

  static Offset _insideCourt(Offset ball, DuelCourtGeometry geometry) {
    final radius = DuelCourtBall.radius(geometry.scale);
    final lowest = math.max(radius, geometry.courtHeight - radius);
    final y = math.min(lowest, math.max(radius, ball.dy));
    final left = geometry.edgeAt(y) + radius;
    final right = math.max(left, geometry.size.width - left);
    return Offset(math.min(right, math.max(left, ball.dx)), y);
  }

  DuelSpots _spotsOf(PredictionDuelSide side) => DuelSpots.of(
    duelAthletesOf(widget.game.team(side)).length,
    isLive: widget.game.isLive,
  );

  /// Onde a bola descansa: no meio da rede ou pousada no meu lado.
  Offset _restIn(DuelCourtGeometry geometry) {
    final pick = widget.game.pick;
    if (pick == null) {
      return Offset(geometry.size.width / 2, geometry.netCenterY);
    }
    return geometry.isCompact
        ? DuelCourtCompactSide.ballRest(geometry, pick)
        : geometry.place(pick, _spotsOf(pick).ball);
  }

  DuelCourtGeometry _measure(BoxConstraints box, TextScaler textScaler) {
    final width = box.hasBoundedWidth
        ? box.maxWidth
        : DuelCourtGeometry.designWidth;
    final height = box.hasBoundedHeight
        ? box.maxHeight
        : DuelCourtGeometry.designHeight *
              width /
              DuelCourtGeometry.designWidth;
    final game = widget.game;
    double contentOf(PredictionDuelTeam team) => DuelCourtSide.contentHeight(
      team,
      isLive: game.isLive,
      textScaler: textScaler,
    );
    DuelCourtGeometry fitting(double content, {bool isCompact = false}) =>
        DuelCourtGeometry(
          size: Size(width, height),
          isFinal: game.isFinal,
          isCompact: isCompact,
          contentHeight: content,
          shift: switch (game.pick) {
            PredictionDuelSide.a => 1,
            PredictionDuelSide.b => -1,
            null => 0,
          },
        );
    final compact = fitting(DuelCourtCompactSide.disc, isCompact: true);
    if (height < DuelCourtGeometry.alwaysCompactBelow) return compact;
    final roomy = fitting(
      math.max(contentOf(game.sideA), contentOf(game.sideB)),
    );
    final nameSize = math.min(
      DuelCourtSide.nameSize(game.sideA, isLive: game.isLive),
      DuelCourtSide.nameSize(game.sideB, isLive: game.isLive),
    );
    final isReadable =
        textScaler.scale(nameSize * roomy.scale) >= _smallestName;
    return isReadable || !roomy.isSquashed ? roomy : compact;
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.game.semanticLabel,
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, box) {
            final settled = _measure(box, textScaler);
            return SizedBox.fromSize(
              size: settled.size,
              // A chave faz a troca de jogo aparecer pronta, sem animar de uma
              // partida para a outra.
              child: KeyedSubtree(
                key: ValueKey(widget.game.matchId),
                child: DuelCourtScene(
                  game: widget.game,
                  settled: settled,
                  isStill: _isStill,
                  preview: _preview,
                  pressed: _pressed,
                  onTapSide: _onTapSide,
                  onPressedSide: (side) => setState(() => _pressed = side),
                  front: [
                    if (widget.game.isOpen) ...[
                      if (_showsPickLabel && !settled.isCompact)
                        _pickLabel(settled),
                      _ball(settled),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  bool get _showsPickLabel {
    final pick = widget.game.pick;
    return pick != null && !_isHolding && _spotsOf(pick).showsPickLabel;
  }

  Widget _pickLabel(DuelCourtGeometry settled) {
    final rest = _restIn(settled);
    return Positioned(
      left: rest.dx,
      top: rest.dy + _labelDrop * settled.scale,
      child: FractionalTranslation(
        translation: const Offset(-0.5, 0),
        child: DuelPickLabel(
          key: ValueKey(widget.game.pick),
          scale: settled.scale,
          widthScale: settled.widthScale,
          duration: _time(DuelCourtMotion.label),
        ),
      ),
    );
  }

  Widget _ball(DuelCourtGeometry settled) {
    final target = DuelCourtBall.targetSize(settled.scale);
    return AnimatedBuilder(
      animation: Listenable.merge([_held, _settle, _hint]),
      builder: (context, ball) {
        final at = _ballAt = _held.value ?? _looseBall(settled);
        return Positioned(
          left: at.dx - target / 2,
          top: at.dy - target / 2,
          child: ball!,
        );
      },
      child: DuelCourtBall(
        sport: widget.sport,
        scale: settled.scale,
        lift: _isHolding ? _heldScale : 1,
        liftDuration: _time(DuelCourtMotion.tone),
        onStart: _canPick ? _onGrab : null,
        onMove: (delta) => _onPull(delta, settled),
        onRelease: () => _onLetGo(isCancelled: false),
        onCancel: () => _onLetGo(isCancelled: true),
      ),
    );
  }

  Offset _looseBall(DuelCourtGeometry settled) {
    final rest = _restIn(settled);
    if (_settle.value < 1) {
      final t = DuelCourtMotion.ballCurve.transform(_settle.value);
      return Offset.lerp(_settleFrom ?? rest, rest, t)!;
    }
    final swing = (_hint.value - _hintDelay) / (1 - _hintDelay);
    if (swing <= 0 || swing >= 1) return rest;
    final wave = math.sin(swing * _hintLoops * 2 * math.pi);
    return rest.translate(0, -_hintReach * settled.scale * wave);
  }
}
