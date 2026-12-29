import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_typography.dart';
import 'triage_news_style.dart';

/// Deslizar uma linha: para a direita marca lida e volta; para a esquerda
/// revela "Dispensar" e, até o fim, dispensa.
class TriageNewsSwipe extends StatefulWidget {
  const TriageNewsSwipe({
    super.key,
    required this.id,
    required this.isUnread,
    required this.isPresent,
    required this.openRow,
    required this.onMarkRead,
    required this.onDismiss,
    required this.child,
  });

  final String id;
  final bool isUnread;

  /// `false` enquanto a linha dispensada termina de sair.
  final bool isPresent;

  /// A linha com "Dispensar" à mostra: uma por vez na lista.
  final ValueNotifier<String?> openRow;
  final VoidCallback onMarkRead;
  final VoidCallback onDismiss;
  final Widget child;

  @override
  State<TriageNewsSwipe> createState() => _TriageNewsSwipeState();
}

class _TriageNewsSwipeState extends State<TriageNewsSwipe>
    with SingleTickerProviderStateMixin {
  static const double _openOffset = -104;
  static const double _dismissOffset = -200;
  static const double _readOffset = 80;
  static const double _rightLimit = 110;

  /// Já lida não tem o que marcar: a linha só cede um pouco.
  static const double _readResistance = 0.12;
  static const double _flingVelocity = 700;

  /// Quase sem passar do ponto: passar mostraria a cor do outro lado.
  static final _spring = SpringDescription(
    mass: 1,
    stiffness: 320,
    damping: 34,
  );

  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  double _finger = 0;
  bool _isDragging = false;

  bool get _isOpen => widget.openRow.value == widget.id;

  @override
  void initState() {
    super.initState();
    widget.openRow.addListener(_onOpenRowChanged);
  }

  @override
  void didUpdateWidget(TriageNewsSwipe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.openRow != widget.openRow) {
      oldWidget.openRow.removeListener(_onOpenRowChanged);
      widget.openRow.addListener(_onOpenRowChanged);
    }
    // "Desfazer" antes de terminar de sair.
    if (widget.isPresent && !oldWidget.isPresent) unawaited(_settle(0));
  }

  @override
  void dispose() {
    widget.openRow.removeListener(_onOpenRowChanged);
    _x.dispose();
    super.dispose();
  }

  void _onOpenRowChanged() {
    setState(() {});
    if (_isOpen || _isDragging || !widget.isPresent) return;
    if (_x.value > _dismissOffset && _x.value < 0) unawaited(_settle(0));
  }

  void _release() {
    if (_isOpen) widget.openRow.value = null;
  }

  Future<void> _settle(double target, {double velocity = 0}) async {
    if (MediaQuery.disableAnimationsOf(context)) {
      _x.value = target;
      return;
    }
    await _x
        .animateWith(
          SpringSimulation(
            _spring,
            _x.value,
            target,
            velocity,
            snapToEnd: true,
          ),
        )
        .orCancel
        .catchError((_) {}, test: (error) => error is TickerCanceled);
  }

  void _onStart(DragStartDetails _) {
    _x.stop();
    _isDragging = true;
    _finger = _x.value;
    widget.openRow.value = null;
  }

  void _onUpdate(DragUpdateDetails details) {
    final before = _x.value;
    _finger += details.delta.dx;
    final resistance = widget.isUnread ? 1.0 : _readResistance;
    _x.value = _finger > 0
        ? math.min(_rightLimit, _finger * resistance)
        : _finger;
    final hasCrossed =
        (before > _dismissOffset) != (_x.value > _dismissOffset) ||
        (before < _readOffset) != (_x.value < _readOffset);
    if (hasCrossed) unawaited(HapticFeedback.selectionClick());
  }

  void _onEnd(DragEndDetails details) {
    _isDragging = false;
    final velocity = details.velocity.pixelsPerSecond.dx;
    if (_x.value <= _dismissOffset) return _dismiss();
    if (_x.value >= _readOffset && widget.isUnread) widget.onMarkRead();
    final opens =
        _x.value < 0 &&
        velocity < _flingVelocity &&
        (_x.value < _openOffset / 2 || velocity < -_flingVelocity);
    if (opens) widget.openRow.value = widget.id;
    unawaited(_settle(opens ? _openOffset : 0, velocity: velocity));
  }

  void _dismiss() {
    _release();
    unawaited(HapticFeedback.lightImpact());
    unawaited(_leave());
    widget.onDismiss();
  }

  /// Sai pela esquerda; se ninguém tirou a linha da lista, ela volta.
  Future<void> _leave() async {
    if (MediaQuery.disableAnimationsOf(context)) {
      _x.value = 0;
      return;
    }
    await _settle(-(context.size?.width ?? 0));
    if (mounted && widget.isPresent && _x.value < _dismissOffset) {
      await _settle(0);
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragStart: _onStart,
    onHorizontalDragUpdate: _onUpdate,
    onHorizontalDragEnd: _onEnd,
    child: ClipRect(
      child: AnimatedBuilder(
        animation: _x,
        child: _isOpen ? _closesOnTap(widget.child) : widget.child,
        builder: (context, child) => Stack(
          children: [
            Transform.translate(offset: Offset(_x.value, 0), child: child),
            if (_x.value > 0) _ReadZone(width: _x.value),
            if (_x.value < 0)
              _DismissZone(
                width: -_x.value,
                isArmed: _x.value <= _dismissOffset,
                buttonWidth: -_openOffset,
                onTap: _dismiss,
              ),
          ],
        ),
      ),
    ),
  );

  Widget _closesOnTap(Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: _release,
    child: AbsorbPointer(child: child),
  );
}

/// Só o pedaço que a linha descobriu, sem fundo atrás dela.
class _ReadZone extends StatelessWidget {
  const _ReadZone({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    return Positioned(
      left: 0,
      top: 0,
      bottom: 0,
      width: width,
      child: ColoredBox(
        color: style.readZone,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            maxWidth: double.infinity,
            child: Center(
              widthFactor: 1,
              child: Padding(
                padding: const EdgeInsets.only(left: kTriageNewsSideInset),
                child: Text('Lida', style: _zoneText(style.colors.win)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DismissZone extends StatelessWidget {
  const _DismissZone({
    required this.width,
    required this.isArmed,
    required this.buttonWidth,
    required this.onTap,
  });

  final double width;
  final double buttonWidth;

  /// Soltar agora já dispensa.
  final bool isArmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    return Positioned(
      right: 0,
      top: 0,
      bottom: 0,
      width: width,
      child: Material(
        color: isArmed ? style.dismissArmed : style.dismissZone,
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          onTap: onTap,
          child: OverflowBox(
            alignment: Alignment.centerRight,
            minWidth: buttonWidth,
            maxWidth: buttonWidth,
            child: Center(
              child: Text(
                'Dispensar',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: _zoneText(
                  isArmed ? style.onDismissArmed : style.onDismissZone,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _zoneText(Color color) =>
    AppTypography.ui(fontSize: 14, fontWeight: FontWeight.w700, color: color);
