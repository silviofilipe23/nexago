import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_body.dart';
import 'ticket_confirmed.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_pressable.dart';
import 'ticket_shape.dart';
import 'ticket_stub.dart';
import 'ticket_tray.dart';

/// Em que ponto da resposta o bilhete está.
enum InviteTicketPhase {
  /// Normal: mostra os botões do contrato.
  idle,

  /// Acabou de aceitar: no lugar dos botões, a confirmação
  /// ([InviteTicketView.accepted]), com o canhoto no tom confirmado.
  confirmed,
}

/// O bilhete cheio de um convite ou jogo: canhoto (estado, dia, hora, local),
/// picote e corpo (pessoas, recado, vagas, ações).
///
/// O bilhete inteiro abre o detalhe ([onOpen]). Com
/// [InviteTicketView.canRespond], mostra Recusar ([onDecline]) e Aceitar
/// convite ([onAccept]) e abre a bandeja com as mesmas duas ações no arrasto
/// para a direita. [busy] trava os botões enquanto a ação roda.
/// [highlighted] acende o contorno por um instante (o "próximo" do topo).
class InviteTicket extends StatefulWidget {
  const InviteTicket({
    super.key,
    required this.view,
    required this.onOpen,
    this.onAccept,
    this.onDecline,
    this.onAlternative,
    this.onAction,
    this.busy = false,
    this.phase = InviteTicketPhase.idle,
    this.highlighted = false,
  });

  final InviteTicketView view;
  final VoidCallback onOpen;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  /// Toque em "Sugerir 10:00" ([InviteTicketView.alternative]).
  final VoidCallback? onAlternative;

  /// Toque no botão único ([InviteTicketView.action]).
  final VoidCallback? onAction;
  final bool busy;
  final InviteTicketPhase phase;
  final bool highlighted;

  @override
  State<InviteTicket> createState() => _InviteTicketState();
}

class _InviteTicketState extends State<InviteTicket>
    with TickerProviderStateMixin {
  /// 0: os botões; 1: a confirmação no lugar deles.
  late final AnimationController _fold = AnimationController(
    vsync: this,
    duration: TicketMotion.foldTime,
    value: _confirmed ? 1 : 0,
  );

  /// Carimbo e varredura de luz, uma vez só, na hora de aceitar.
  late final AnimationController _flourish = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1020),
    value: _confirmed ? 1 : 0,
  );
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: TicketMotion.ringTime,
  );

  late final CurvedAnimation _folding = CurvedAnimation(
    parent: _fold,
    curve: TicketMotion.fold,
  );
  late final Animation<double> _stamp = _flourish.drive(_stampScale);
  late final Animation<double> _sweep = _flourish.drive(
    CurveTween(
      curve: const Interval(0.12, 1, curve: Cubic(0.3, 0.6, 0.3, 1)),
    ),
  );

  /// Cresce, passa um pouco do ponto e assenta, na primeira metade.
  static final Animatable<double> _stampScale = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.3, end: 1.14), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 1.14, end: 1.0), weight: 40),
  ]).chain(CurveTween(curve: const Interval(0, 0.45)));

  bool _ringPending = false;

  bool get _confirmed =>
      widget.phase == InviteTicketPhase.confirmed &&
      widget.view.accepted != null;

  @override
  void initState() {
    super.initState();
    _ringPending = widget.highlighted;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ringPending) return;
    _ringPending = false;
    _playRing();
  }

  @override
  void didUpdateWidget(InviteTicket old) {
    super.didUpdateWidget(old);
    final wasConfirmed =
        old.phase == InviteTicketPhase.confirmed && old.view.accepted != null;
    if (_confirmed != wasConfirmed) _playConfirm();
    if (widget.highlighted && !old.highlighted) _playRing();
  }

  @override
  void dispose() {
    _folding.dispose();
    _fold.dispose();
    _flourish.dispose();
    _ring.dispose();
    super.dispose();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  void _playConfirm() {
    if (_still) {
      _fold.value = _confirmed ? 1 : 0;
      _flourish.value = _fold.value;
    } else if (_confirmed) {
      _fold.forward();
      _flourish.forward(from: 0);
    } else {
      // A resposta falhou: volta aos botões, sem festa.
      _fold.reverse();
      _flourish.stop();
    }
  }

  /// Parado, o contorno fica aceso enquanto [InviteTicket.highlighted] durar.
  void _playRing() {
    if (!_still) _ring.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final accepted = _confirmed ? widget.view.accepted : null;
    return TicketTextScale(
      child: TicketTray(
        enabled: widget.view.canRespond && !_confirmed && !widget.busy,
        onAccept: widget.onAccept,
        onDecline: widget.onDecline,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          button: true,
          label: widget.view.semanticLabel,
          onTap: widget.onOpen,
          child: TicketPressable(
            onTap: widget.onOpen,
            pressedScale: 0.978,
            child: RepaintBoundary(child: _ringed(_paper(accepted))),
          ),
        ),
      ),
    );
  }

  Widget _paper(InviteTicketAccepted? accepted) => TicketFrame(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TicketStub(view: widget.view, accepted: accepted),
                TicketBody(
                  view: widget.view,
                  accepted: accepted,
                  confirm: _folding,
                  stamp: _stamp,
                  locked: widget.busy || _confirmed,
                  onAccept: widget.onAccept,
                  onDecline: widget.onDecline,
                  onAlternative: widget.onAlternative,
                  onAction: widget.onAction,
                ),
              ],
            ),
            if (accepted != null)
              Positioned.fill(child: TicketSweep(progress: _sweep)),
          ],
        ),
      );

  Widget _ringed(Widget child) => CustomPaint(
        foregroundPainter: _RingPainter(
          progress: _ring,
          color: context.themeColors.ticketRing,
          lit: _still && widget.highlighted,
        ),
        child: child,
      );
}

/// Contorno por fora do bilhete: acende, segura e apaga.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.lit,
  }) : super(repaint: progress);

  static const double _width = 2;

  static final Animatable<double> _glow = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 25),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 40),
  ]);

  final Animation<double> progress;
  final Color color;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final glow = lit ? 1.0 : _glow.evaluate(progress);
    if (glow <= 0) return;
    canvas.drawRRect(
      TicketFrame.radius.toRRect(Offset.zero & size).inflate(_width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width
        ..color = color.withValues(alpha: color.a * glow),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.lit != lit || old.color != color || old.progress != progress;
}
