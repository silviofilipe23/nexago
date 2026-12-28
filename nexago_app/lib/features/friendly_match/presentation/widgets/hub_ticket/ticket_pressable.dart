import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';

/// Toque com a resposta do desenho: encolhe sob o dedo e, nos botões, clareia.
///
/// Um dentro do outro (botão no bilhete), só o de dentro responde: é o
/// `InkWell` que resolve isso. Travado ([onTap] nulo), continua recebendo o
/// toque, para ele não cair no bilhete embaixo.
///
/// Não descreve nada para o leitor de tela: isso fica com quem usa.
class TicketPressable extends StatefulWidget {
  const TicketPressable({
    super.key,
    required this.onTap,
    required this.child,
    this.pressedScale = 0.955,
    this.highlightRadius,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double pressedScale;

  /// Cantos do realce. Sem ele, só encolhe.
  final BorderRadius? highlightRadius;

  @override
  State<TicketPressable> createState() => _TicketPressableState();
}

class _TicketPressableState extends State<TicketPressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 100),
    reverseDuration: const Duration(milliseconds: 180),
  )..addStatusListener(_releaseWhenDown);
  late final CurvedAnimation _eased = CurvedAnimation(
    parent: _press,
    curve: TicketMotion.ease,
    reverseCurve: Curves.easeOut,
  );
  bool _held = false;

  @override
  void dispose() {
    _eased.dispose();
    _press.dispose();
    super.dispose();
  }

  /// Toque rápido solta antes de encolher: termina a descida e só então volta.
  void _releaseWhenDown(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_held) _press.reverse();
  }

  void _setHeld(bool held) {
    if (widget.onTap == null && held) return;
    _held = held;
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (held) {
      _press.forward();
    } else if (_press.isCompleted) {
      _press.reverse();
    }
  }

  static void _swallow() {}

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale:
            Tween<double>(begin: 1, end: widget.pressedScale).animate(_eased),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            excludeFromSemantics: true,
            canRequestFocus: widget.onTap != null,
            onTap: widget.onTap ?? _swallow,
            onHighlightChanged: _setHeld,
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            borderRadius: widget.highlightRadius,
            child: _highlighted(context),
          ),
        ),
      );

  Widget _highlighted(BuildContext context) {
    final radius = widget.highlightRadius;
    if (radius == null) return widget.child;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: FadeTransition(
              opacity: _press,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.themeColors.ticketPress,
                  borderRadius: radius,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
