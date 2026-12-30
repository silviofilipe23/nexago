import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_face.dart';
import 'wallet_look.dart';
import 'wallet_metrics.dart';
import 'wallet_shape.dart';
import 'wallet_stub.dart';

/// A pilha de ingressos: o da frente inteiro e as bordas dos próximos. Para o
/// lado passa o ingresso; para baixo abre a lista. Tocar numa borda e o botão
/// "Todas" fazem o mesmo.
class WalletPile extends StatefulWidget {
  const WalletPile({
    super.key,
    required this.tickets,
    required this.index,
    required this.changingId,
    required this.now,
    required this.todayKey,
    required this.metrics,
    required this.actions,
    required this.onIndex,
    required this.onOpenAll,
  });

  final List<WalletTicket> tickets;
  final int index;

  /// O ingresso que voltou a perguntar "Vou" / "Não vou".
  final String? changingId;
  final DateTime now;
  final String todayKey;
  final WalletMetrics metrics;
  final WalletActions actions;
  final ValueChanged<int> onIndex;
  final VoidCallback onOpenAll;

  @override
  State<WalletPile> createState() => _WalletPileState();
}

typedef _Spot = ({
  double inset,
  double top,
  double height,
  double shift,
  double tilt,
});

class _WalletPileState extends State<WalletPile> with TickerProviderStateMixin {
  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );
  late final _spread = AnimationController(vsync: this);
  double _dragFrom = 0;

  /// Distância do dedo que passa um ingresso, e a que abre a carteira.
  static const double _turnDistance = 300;
  static const double _openDistance = 160;
  static const double _turnAt = 0.22;
  static const double _openAt = 0.45;
  static const double _flick = 500;

  /// Na ponta, a pilha cede só um pouco.
  static const double _rubber = 0.18;
  static const double _exitShift = -420;
  static const double _exitTilt = -9 * math.pi / 180;
  static const double _step = 6;
  static const double _spreadStep = 16;

  int get _last => widget.tickets.length - 1;

  @override
  void didUpdateWidget(WalletPile old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index && _position.value <= _last) return;
    if (old.tickets.length != widget.tickets.length) {
      _position.value = widget.index.toDouble();
    } else {
      _settle(widget.index);
    }
  }

  @override
  void dispose() {
    _position.dispose();
    _spread.dispose();
    super.dispose();
  }

  void _settle(int index) => _position.animateTo(
    index.toDouble(),
    duration: ClassTicketLook.motion(context, WalletLook.move),
    curve: WalletLook.curve,
  );

  void _onTurnStart(DragStartDetails _) {
    _position.stop();
    _dragFrom = 0;
  }

  void _onTurn(DragUpdateDetails d) {
    _dragFrom -= d.delta.dx / _turnDistance;
    final from = widget.index;
    final isEnd = _dragFrom > 0 ? from == _last : from == 0;
    _position.value =
        from + (isEnd ? _dragFrom * _rubber : _dragFrom.clamp(-0.98, 0.98));
  }

  void _onTurnEnd(DragEndDetails d) {
    final speed = -d.velocity.pixelsPerSecond.dx;
    final step = switch (_dragFrom) {
      final x when x > _turnAt || x > 0 && speed > _flick => 1,
      final x when x < -_turnAt || x < 0 && speed < -_flick => -1,
      _ => 0,
    };
    final next = (widget.index + step).clamp(0, _last);
    _settle(next);
    if (next != widget.index) widget.onIndex(next);
  }

  void _onOpen(DragUpdateDetails d) =>
      _spread.value += d.delta.dy / _openDistance;

  void _onOpenEnd(DragEndDetails d) {
    if (_spread.value > _openAt || d.velocity.pixelsPerSecond.dy > _flick) {
      widget.onOpenAll();
    }
    _spread.animateTo(
      0,
      duration: ClassTicketLook.motion(context, WalletLook.move),
      curve: WalletLook.curve,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth - WalletLook.margin * 2;
      final layouts = <int, WalletPileLayout>{};
      WalletPileLayout layoutAt(int n) =>
          layouts[n] ??= widget.metrics.layout(widget.tickets[n], _last - n);
      final faces = <int, Widget>{};
      final stubs = <int, Widget>{};
      final pile = GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onHorizontalDragStart: _onTurnStart,
        onHorizontalDragUpdate: _onTurn,
        onHorizontalDragEnd: _onTurnEnd,
        onHorizontalDragCancel: () => _settle(widget.index),
        onVerticalDragUpdate: widget.metrics.scrolls ? null : _onOpen,
        onVerticalDragEnd: widget.metrics.scrolls ? null : _onOpenEnd,
        child: SizedBox(
          height: widget.metrics.height,
          child: AnimatedBuilder(
            animation: Listenable.merge([_position, _spread]),
            builder: (context, _) {
              final position = _position.value;
              final from = position.floor().clamp(0, _last);
              final shown = layoutAt(from).edges.length;
              final to = math.min(_last, from + shown + 3);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  if (_last > 0 && position > _last - 0.5)
                    _LastNote(
                      room:
                          widget.metrics.height -
                          WalletMetrics.gapBottom -
                          layoutAt(_last).front,
                    ),
                  for (var i = to; i >= from; i--)
                    _card(
                      i,
                      position: position,
                      width: width,
                      layoutAt: layoutAt,
                      face: faces[i] ??= _face(i, layoutAt(i)),
                      stub: stubs[i] ??= _stub(i),
                    ),
                ],
              );
            },
          ),
        ),
      );
      return widget.metrics.scrolls ? SingleChildScrollView(child: pile) : pile;
    },
  );

  Widget _face(int i, WalletPileLayout layout) => WalletFace(
    ticket: widget.tickets[i],
    hour: layout.hour,
    now: widget.now,
    todayKey: widget.todayKey,
    isLarge: widget.metrics.isLarge,
    onTap: () => widget.actions.onOpen(widget.tickets[i]),
  );

  Widget _stub(int i) {
    final ticket = widget.tickets[i];
    return WalletStub(
      ticket: ticket,
      isChanging: ticket.id == widget.changingId,
      actions: widget.actions,
    );
  }

  /// Onde fica o ingresso [i] com o [n] à frente.
  _Spot _spotAt(int i, int n, WalletPileLayout Function(int) layoutAt) {
    final base = widget.metrics.height - WalletMetrics.gapBottom;
    // O que já saiu guarda o tamanho com que estava à frente.
    final layout = layoutAt(math.min(i, n));
    final front = base - layout.front;
    final upper = layout.front - widget.metrics.stub;
    final depth = i - n;
    if (depth <= 0) {
      return (
        inset: 0,
        top: front,
        height: upper,
        shift: depth * -_exitShift,
        tilt: depth * -_exitTilt,
      );
    }
    final shown = layout.edges.length;
    final top =
        front -
        layout.edges.take(depth).fold(0.0, (sum, e) => sum + e) -
        WalletMetrics.sliver * (depth - shown).clamp(0, 2);
    return (
      inset: _step * math.min(depth, shown + 2),
      top: top,
      // Continua por baixo do da frente.
      height: front + WalletLook.band * 2 - top,
      shift: 0,
      tilt: 0,
    );
  }

  Widget _card(
    int i, {
    required double position,
    required double width,
    required WalletPileLayout Function(int) layoutAt,
    required Widget face,
    required Widget stub,
  }) {
    final n = position.floor().clamp(0, _last);
    final next = math.min(n + 1, _last);
    final part = position - n;
    final a = _spotAt(i, n, layoutAt), b = _spotAt(i, next, layoutAt);
    double mix(double Function(_Spot) of) => lerpDouble(of(a), of(b), part)!;
    final depth = i - position;
    final edges = layoutAt(n).edges;
    final shown = edges.length;
    final behind = math.max(0.0, depth);
    final spread =
        _spread.value * _spreadStep * math.max(0, shown + 1 - behind);
    final inset = mix((s) => s.inset);
    final isOut = depth > shown + 2.5 || depth <= -1;
    return Positioned(
      key: ValueKey(widget.tickets[i].id),
      left: WalletLook.margin + inset,
      width: width - inset * 2,
      top: mix((s) => s.top) + spread,
      height: mix((s) => s.height) + (depth < 1 ? widget.metrics.stub : 0),
      child: Visibility(
        visible: !isOut,
        child: IgnorePointer(
          ignoring: depth < -0.05,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.translationValues(
              // Na ponta, puxar para trás leva o papel junto.
              position < 0 ? position * _exitShift : mix((s) => s.shift),
              0,
              0,
            )..rotateZ(mix((s) => s.tilt)),
            child: _WalletPaper(
              ticket: widget.tickets[i],
              depth: depth,
              stubHeight: widget.metrics.stub,
              face: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: width,
                maxWidth: width,
                minHeight: layoutAt(i).front - widget.metrics.stub,
                maxHeight: layoutAt(i).front - widget.metrics.stub,
                child: face,
              ),
              stub: stub,
              edge: depth > 0.05 && depth <= shown + 0.99 && shown > 0
                  ? WalletEdge(
                      ticket: widget.tickets[i],
                      todayKey: widget.todayKey,
                      height: edges[(depth.round() - 1).clamp(0, shown - 1)],
                      onTap: () => widget.onIndex(i),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Acima da última aula não há mais bordas: diz que a pilha acabou.
class _LastNote extends StatelessWidget {
  const _LastNote({required this.room});

  final double room;

  @override
  Widget build(BuildContext context) {
    if (room < WalletTextScale.of(context).line(13, 20) + 12) {
      return const SizedBox.shrink();
    }
    return Positioned(
      left: WalletLook.margin,
      right: WalletLook.margin,
      top: 0,
      height: room,
      child: Center(
        child: Text(
          'Última aula marcada',
          style: ClassTicketText.sora(
            13,
            weight: FontWeight.w500,
            color: context.themeColors.onSurfaceMuted,
            line: 20,
          ),
        ),
      ),
    );
  }
}

/// O papel de um ingresso, no ponto [depth] da pilha: 0 à frente, 1 logo
/// atrás. Entre um e outro, a borda se desfaz no corpo.
class _WalletPaper extends StatelessWidget {
  const _WalletPaper({
    required this.ticket,
    required this.depth,
    required this.stubHeight,
    required this.face,
    required this.stub,
    required this.edge,
  });

  final WalletTicket ticket;
  final double depth;
  final double stubHeight;
  final Widget face;
  final Widget stub;
  final Widget? edge;

  static const double _shadePerStep = 0.055;
  static const double _maxShade = 0.3;

  @override
  Widget build(BuildContext context) {
    final paper = WalletPaperLook.of(ticket.paper);
    final isDraft = ticket.paper == WalletPaper.draft;
    final isFront = depth < 1;
    final faceOpacity = (1 - math.max(0, depth) * 2.6).clamp(0.0, 1.0);
    final shade = math.min(_maxShade, math.max(0, depth) * _shadePerStep);
    const top = BorderRadius.vertical(top: Radius.circular(WalletLook.radius));
    final body = DecoratedBox(
      decoration: BoxDecoration(gradient: paper.fill),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (faceOpacity > 0) Opacity(opacity: faceOpacity, child: face),
          IgnorePointer(
            child: ColoredBox(color: AppColors.black.withValues(alpha: shade)),
          ),
          if (edge != null)
            Align(
              alignment: Alignment.topCenter,
              child: Opacity(
                opacity: ((depth - 0.3) / 0.3).clamp(0.0, 1.0),
                child: edge,
              ),
            ),
          if (!isDraft)
            Align(
              alignment: Alignment.topCenter,
              child: Container(height: 1, color: paper.edge),
            ),
        ],
      ),
    );
    final sheet = Stack(
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 60,
          child: _Shadow(),
        ),
        Positioned.fill(
          bottom: isFront ? stubHeight : 0,
          child: isFront && !isDraft
              ? ClipPath(
                  clipper: const WalletCutClipper(WalletCut.bottom),
                  child: body,
                )
              : ClipRRect(borderRadius: top, child: body),
        ),
        if (isFront && faceOpacity > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: stubHeight,
            child: Opacity(
              opacity: faceOpacity,
              child: isDraft
                  ? ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(WalletLook.radius),
                      ),
                      child: stub,
                    )
                  : stub,
            ),
          ),
      ],
    );
    return isDraft
        ? CustomPaint(
            foregroundPainter: const WalletDashedEdge(
              color: WalletPaperLook.draftEdge,
            ),
            child: sheet,
          )
        : sheet;
  }
}

/// A sombra que cada papel faz no de trás, só no alto.
class _Shadow extends StatelessWidget {
  const _Shadow();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(WalletLook.radius),
      boxShadow: [
        BoxShadow(
          color: AppColors.black.withValues(alpha: 0.42),
          offset: const Offset(0, -4),
          blurRadius: 10,
        ),
      ],
    ),
  );
}
