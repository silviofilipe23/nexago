import 'dart:async';

import 'package:flutter/material.dart';

import '../../../domain/agenda/class_ticket_models.dart';
import 'class_ticket_look.dart';

/// A faixa do alto, na cor do momento. Quando ele muda, a cor nova varre a
/// antiga da esquerda para a direita.
class ClassTicketBand extends StatefulWidget {
  const ClassTicketBand({
    super.key,
    required this.ticket,
    required this.palette,
  });

  final ClassTicket ticket;
  final ClassTicketPalette palette;

  @override
  State<ClassTicketBand> createState() => _ClassTicketBandState();
}

class _ClassTicketBandState extends State<ClassTicketBand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: ClassTicketLook.flip,
    value: 1,
  );
  late Color _under = widget.palette.band;

  @override
  void didUpdateWidget(ClassTicketBand old) {
    super.didUpdateWidget(old);
    if (old.palette.band == widget.palette.band) return;
    _under = old.palette.band;
    if (MediaQuery.disableAnimationsOf(context)) return;
    unawaited(_sweep.forward(from: 0));
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: ClassTicketLook.bandHeight,
    child: CustomPaint(
      painter: _SweepPainter(
        sweep: CurvedAnimation(parent: _sweep, curve: ClassTicketLook.curve),
        under: _under,
        over: widget.palette.band,
      ),
      child: _label(),
    ),
  );

  Widget _label() {
    final ink = widget.palette.onBand;
    final corner = widget.ticket.back?.cornerLabel;
    return Padding(
      padding: EdgeInsets.only(
        left: ClassTicketLook.textInset,
        // O canto dobrado come a ponta da faixa.
        right: corner == null
            ? ClassTicketLook.textInset
            : ClassTicketLook.fold + 10,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                widget.ticket.band,
                maxLines: 1,
                style: ClassTicketText.mono(12, color: ink),
              ),
            ),
          ),
          if (corner != null) ...[
            const SizedBox(width: 12),
            Text(
              corner,
              maxLines: 1,
              style: ClassTicketText.mono(
                11,
                color: ink,
              ).copyWith(letterSpacing: 0.66),
            ),
          ],
        ],
      ),
    );
  }
}

class _SweepPainter extends CustomPainter {
  _SweepPainter({required this.sweep, required this.under, required this.over})
    : super(repaint: sweep);

  final Animation<double> sweep;
  final Color under;
  final Color over;

  @override
  void paint(Canvas canvas, Size size) {
    if (sweep.value < 1) {
      canvas.drawRect(Offset.zero & size, Paint()..color = under);
    }
    canvas.drawRect(
      Offset.zero & Size(size.width * sweep.value, size.height),
      Paint()..color = over,
    );
  }

  @override
  bool shouldRepaint(_SweepPainter old) =>
      old.under != under || old.over != over;
}
