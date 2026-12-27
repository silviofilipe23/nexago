import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import 'ticket_buttons.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_pressable.dart';
import 'ticket_shape.dart';

/// Arrastar [child] para a direita revela, por trás dele, Aceitar e Recusar.
/// O arrasto só revela: responder exige o toque.
///
/// Vive dentro do pager dos grupos: com a bandeja fechada, arrastar para a
/// esquerda é dele ([_TrayDragRecognizer]).
class TicketTray extends StatefulWidget {
  const TicketTray({
    super.key,
    required this.enabled,
    required this.onAccept,
    required this.onDecline,
    required this.child,
  });

  /// Desligar com a bandeja aberta a fecha.
  final bool enabled;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final Widget child;

  @override
  State<TicketTray> createState() => _TicketTrayState();
}

class _TicketTrayState extends State<TicketTray>
    with SingleTickerProviderStateMixin {
  /// Quanto arrastar para ela ficar aberta; já aberta, até onde voltar sem
  /// fechar.
  static const double _openFrom = 60;
  static const double _keepFrom = 110;

  /// Passou da bandeja: o que ainda anda, e quanto de dedo isso custa.
  static const double _stretch = 36;
  static const double _stiffness = 90;

  /// Deslocamento do bilhete, em px.
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
  )..addListener(_trackVisible);

  /// Onde o dedo está, antes da resistência. Nulo sem arrasto.
  double? _finger;
  bool _isOpen = false;
  bool _visible = false;

  @override
  void didUpdateWidget(TicketTray old) {
    super.didUpdateWidget(old);
    if (old.enabled && !widget.enabled) _settle(open: false);
  }

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  void _trackVisible() {
    final visible = _offset.value > 0;
    if (visible != _visible) setState(() => _visible = visible);
  }

  static double _resist(double distance) {
    const limit = TicketMetrics.tray;
    if (distance <= limit) return math.max(0, distance);
    return limit + _stretch * (1 - math.exp((limit - distance) / _stiffness));
  }

  void _settle({required bool open}) {
    _finger = null;
    _isOpen = open;
    final target = open ? TicketMetrics.tray : 0.0;
    if (_offset.value == target) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _offset.value = target;
      return;
    }
    _offset.animateTo(
      target,
      duration: TicketMotion.settleTime,
      curve: TicketMotion.settle,
    );
  }

  void _close() => _settle(open: false);

  void _onStart(DragStartDetails _) {
    _finger = _isOpen ? TicketMetrics.tray : 0;
    _offset.stop();
  }

  void _onUpdate(DragUpdateDetails details) {
    final finger = _finger;
    if (finger == null) return;
    final moved = finger + details.delta.dx;
    _finger = moved;
    _offset.value = _resist(moved);
  }

  void _onEnd(DragEndDetails _) {
    final finger = _finger;
    if (finger == null) return;
    _settle(open: finger > (_isOpen ? _keepFrom : _openFrom));
  }

  /// Também chega quando o gesto era de outro: aí não há arrasto a desfazer.
  void _onCancel() {
    if (_finger != null) _close();
  }

  void _respond(VoidCallback? action) {
    _close();
    action?.call();
  }

  @override
  Widget build(BuildContext context) => TapRegion(
        onTapOutside: _visible ? (_) => _close() : null,
        child: RawGestureDetector(
          // Aberta, o vão entre as bolas também segura o arrasto.
          behavior: _visible ? HitTestBehavior.opaque : null,
          gestures: {
            if (widget.enabled)
              _TrayDragRecognizer:
                  GestureRecognizerFactoryWithHandlers<_TrayDragRecognizer>(
                () => _TrayDragRecognizer(
                  isOpen: () => _isOpen,
                  debugOwner: this,
                ),
                (recognizer) => recognizer
                  ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
                  ..onStart = _onStart
                  ..onUpdate = _onUpdate
                  ..onEnd = _onEnd
                  ..onCancel = _onCancel,
              ),
          },
          excludeFromSemantics: true,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (_visible)
                Positioned(
                  left: 8,
                  top: 0,
                  bottom: 0,
                  width: TicketMetrics.tray,
                  child: ExcludeSemantics(
                    child: _TrayButtons(
                      offset: _offset,
                      onAccept: () => _respond(widget.onAccept),
                      onDecline: () => _respond(widget.onDecline),
                    ),
                  ),
                ),
              AnimatedBuilder(
                animation: _offset,
                builder: (context, child) => Transform.translate(
                  offset: Offset(_offset.value, 0),
                  child: child,
                ),
                child: _closesOnTap(),
              ),
            ],
          ),
        ),
      );

  /// Com a bandeja aberta, qualquer toque no bilhete só a fecha.
  Widget _closesOnTap() => Stack(
        children: [
          widget.child,
          if (_visible)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: _close,
              ),
            ),
        ],
      );
}

/// Arrasto horizontal que, com a bandeja fechada, só aceita ir para a
/// direita. Para a esquerda ele nunca reivindica o gesto e o pager em volta
/// vence, como em qualquer outro ponto da lista.
class _TrayDragRecognizer extends HorizontalDragGestureRecognizer {
  _TrayDragRecognizer({required this.isOpen, super.debugOwner});

  final bool Function() isOpen;

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      (globalDistanceMoved > 0 || isOpen()) &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}

class _TrayButtons extends StatelessWidget {
  const _TrayButtons({
    required this.offset,
    required this.onAccept,
    required this.onDecline,
  });

  final Animation<double> offset;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final reveal = offset.drive(
      Animatable<double>.fromCallback(
        (distance) => (distance / TicketMetrics.tray).clamp(0.0, 1.0),
      ),
    );
    return FadeTransition(
      opacity: reveal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _TrayBall(
            label: 'Aceitar',
            icon: Icons.check_rounded,
            iconSize: 28,
            ink: TicketSolid.onBrand,
            edge: TicketSolid.brandEdge,
            fill: ticketBrandFill(TicketSolid.brandBallLift),
            reveal: reveal,
            onTap: onAccept,
          ),
          _TrayBall(
            label: 'Recusar',
            icon: Icons.close_rounded,
            iconSize: 26,
            ink: colors.ticketTrayDeclineInk,
            edge: colors.ticketEdge,
            fill: BoxDecoration(
              color: colors.ticketTrayDecline,
              borderRadius: AppRadii.pillAll,
              border: Border.all(color: colors.ticketHairline),
            ),
            reveal: reveal,
            onTap: onDecline,
          ),
        ],
      ),
    );
  }
}

class _TrayBall extends StatelessWidget {
  const _TrayBall({
    required this.label,
    required this.icon,
    required this.iconSize,
    required this.ink,
    required this.edge,
    required this.fill,
    required this.reveal,
    required this.onTap,
  });

  static const double _width = 76;
  static const double _ball = 60;
  static const double _smallest = 0.55;

  final String label;
  final IconData icon;
  final double iconSize;
  final Color ink;
  final Color edge;
  final BoxDecoration fill;
  final Animation<double> reveal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: _width,
        child: TicketPressable(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: reveal.drive(Tween(begin: _smallest, end: 1)),
                child: CustomPaint(
                  foregroundPainter: TicketEdgePainter(
                    color: edge,
                    radius: AppRadii.pill,
                  ),
                  child: Container(
                    width: _ball,
                    height: _ball,
                    decoration: fill,
                    child: Icon(icon, size: iconSize, color: ink),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                style: ticketSora(
                  13,
                  16,
                  FontWeight.w700,
                  context.themeColors.ticketInk,
                  spacing: 0,
                ),
              ),
            ],
          ),
        ),
      );
}
