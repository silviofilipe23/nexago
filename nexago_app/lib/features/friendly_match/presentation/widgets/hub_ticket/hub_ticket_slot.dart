import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import 'hub_metrics.dart';
import 'hub_motion.dart';
import 'hub_ticket_flow.dart';

/// O lugar de um bilhete na lista. Quando [stage] diz que ele está saindo,
/// desliza, some e fecha a própria altura (com o respiro junto).
class HubTicketSlot extends StatefulWidget {
  const HubTicketSlot({super.key, this.stage, required this.child});

  final HubTicketStage? stage;
  final Widget child;

  @override
  State<HubTicketSlot> createState() => _HubTicketSlotState();
}

class _HubTicketSlotState extends State<HubTicketSlot>
    with SingleTickerProviderStateMixin {
  static const double _acceptedSlide = 70;
  static const double _acceptedScale = 0.94;
  static const double _dismissedSlide = -50;
  static const double _dismissedScale = 0.96;

  late final AnimationController _exit;

  @override
  void initState() {
    super.initState();
    _exit = AnimationController(vsync: this, duration: HubMotion.exit);
    if (_leaving) _exit.forward();
  }

  @override
  void didUpdateWidget(HubTicketSlot old) {
    super.didUpdateWidget(old);
    if (_leaving && _exit.isDismissed) _exit.forward();
  }

  @override
  void dispose() {
    _exit.dispose();
    super.dispose();
  }

  bool get _leaving => widget.stage?.isLeaving ?? false;

  @override
  Widget build(BuildContext context) {
    final dismissed = widget.stage == HubTicketStage.leavingDismissed;
    return IgnorePointer(
      ignoring: _leaving,
      child: ExcludeSemantics(
        excluding: _leaving,
        child: AnimatedBuilder(
          animation: _exit,
          // O `Align` afrouxa a largura; o bilhete ocupa a coluna inteira.
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.only(bottom: HubMetrics.ticketGap),
            child: widget.child,
          ),
          builder: (context, child) => _frame(
            t: _exit.value,
            slide: dismissed ? _dismissedSlide : _acceptedSlide,
            scale: dismissed ? _dismissedScale : _acceptedScale,
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _frame({
    required double t,
    required double slide,
    required double scale,
    required Widget? child,
  }) {
    final slid = HubMotion.exitSlide.transform(t);
    return Transform.translate(
      offset: Offset(slide * slid, 0),
      child: Transform.scale(
        scale: lerpDouble(1, scale, slid),
        child: Opacity(
          opacity: 1 - HubMotion.exitFade.transform(t),
          child: ClipRect(
            clipper: t == 0 ? const _Unclipped() : null,
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: 1 - HubMotion.exitSize.transform(t),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Parado, nada é cortado (a sombra e o contorno passam da borda).
class _Unclipped extends CustomClipper<Rect> {
  const _Unclipped();

  @override
  Rect getClip(Size size) => Rect.largest;

  @override
  bool shouldReclip(_Unclipped oldClipper) => false;
}
