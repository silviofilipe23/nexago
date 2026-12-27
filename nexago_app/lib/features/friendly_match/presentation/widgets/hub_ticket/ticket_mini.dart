import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_pressable.dart';
import 'ticket_shape.dart';
import 'ticket_stub.dart';

/// Bilhete curto do Histórico: canhoto com o dia à esquerda, picote vertical
/// e, à direita, pessoas, estado, objetivo e local. O bilhete inteiro abre o
/// detalhe.
class InviteMiniTicket extends StatelessWidget {
  const InviteMiniTicket({super.key, required this.view, required this.onOpen});

  static const double _stubWidth = 74;

  final InviteTicketView view;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return TicketTextScale(
      child: Semantics(
        container: true,
        button: true,
        label: view.semanticLabel,
        onTap: onOpen,
        excludeSemantics: true,
        child: TicketPressable(
          onTap: onOpen,
          pressedScale: 0.978,
          child: CustomPaint(
            painter: _MiniPaper(
              paper: colors.ticketMini,
              stub: colors.ticketMiniStub,
              dash: colors.ticketMiniDash,
              edge: colors.ticketSoftEdge,
              hairline: colors.isDark ? null : colors.ticketHairline,
            ),
            child: Row(
              children: [
                SizedBox(width: _stubWidth, child: _DayStub(view: view)),
                Expanded(child: _Summary(view: view)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayStub extends StatelessWidget {
  const _DayStub({required this.view});

  final InviteTicketView view;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final small = ticketSora(
      12,
      15,
      FontWeight.w600,
      colors.ticketMuted,
      spacing: 0,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 15, bottom: 14),
      child: Column(
        children: [
          Text(view.weekdayShort, maxLines: 1, style: small),
          const SizedBox(height: 1),
          Text(
            view.dayNumber,
            maxLines: 1,
            style: ticketSora(
              27,
              32,
              FontWeight.w700,
              colors.ticketSoft,
              spacing: -1,
              tabular: true,
            ),
          ),
          Text(view.monthShort, maxLines: 1, style: small),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.view});

  final InviteTicketView view;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final support = ticketSora(
      13,
      18,
      FontWeight.w400,
      colors.ticketMuted,
      spacing: 0,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  view.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ticketSora(
                    16,
                    21,
                    FontWeight.w700,
                    colors.ticketMiniTitle,
                    spacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _MiniStatus(view: view),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            view.subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: support,
          ),
          const SizedBox(height: 1),
          Text(
            '${view.timeLabel} · ${view.placeLabel}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: support,
          ),
        ],
      ),
    );
  }
}

class _MiniStatus extends StatelessWidget {
  const _MiniStatus({required this.view});

  /// Teto do estado, para uma frase comprida não apagar o nome.
  static const double _maxWidth = 150;

  final InviteTicketView view;

  @override
  Widget build(BuildContext context) {
    final color = context.themeColors.ticketQuietTone(view.tone);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ticketStatusIcon(view.statusIcon), size: 15, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              view.statusLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ticketSora(13, 18, FontWeight.w600, color, spacing: -0.1),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniPaper extends CustomPainter {
  const _MiniPaper({
    required this.paper,
    required this.stub,
    required this.dash,
    required this.edge,
    required this.hairline,
  });

  static const double _dashInset = 10;

  final Color paper;
  final Color stub;
  final Color dash;
  final Color edge;
  final Color? hairline;

  @override
  void paint(Canvas canvas, Size size) {
    const stubWidth = InviteMiniTicket._stubWidth;
    final shape = TicketFrame.radius.toRRect(Offset.zero & size);
    final path = Path()..addRRect(shape);
    canvas
      ..drawPath(path, Paint()..color = paper)
      ..save()
      ..clipPath(path)
      ..drawRect(
        Rect.fromLTWH(0, 0, stubWidth, size.height),
        Paint()..color = stub,
      )
      ..restore();
    paintPerforation(
      canvas,
      const Offset(stubWidth, _dashInset),
      Offset(stubWidth, size.height - _dashInset),
      dash,
      width: 1.5,
    );
    if (hairline case final hairline?) paintHairline(canvas, path, hairline);
    paintTopEdge(canvas, path, edge);
  }

  @override
  bool shouldRepaint(_MiniPaper old) =>
      old.paper != paper ||
      old.stub != stub ||
      old.dash != dash ||
      old.edge != edge ||
      old.hairline != hairline;
}
