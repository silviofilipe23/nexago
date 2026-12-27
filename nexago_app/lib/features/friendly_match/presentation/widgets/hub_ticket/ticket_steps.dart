import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_shape.dart';

/// "Como funciona": os três passos (Chame, Feche o jogo, Jogue e avalie).
/// Aparece em Recebidos para quem ainda não tem nada em nenhum grupo.
class InviteHowItWorks extends StatelessWidget {
  const InviteHowItWorks({super.key});

  static const _steps = [
    (
      icon: Icons.send_rounded,
      title: 'Chame',
      text: 'Escolha quem, o dia, a hora e a arena',
    ),
    (
      icon: Icons.event_available_rounded,
      title: 'Feche o jogo',
      text: 'Todo mundo aceitou, ele vai para Jogos',
    ),
    (
      icon: Icons.star_rounded,
      title: 'Jogue e avalie',
      text: 'Check-in na hora, nota depois do jogo',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return TicketTextScale(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Como funciona',
        child: CustomPaint(
          foregroundPainter: TicketEdgePainter(
            color: colors.ticketSoftEdge,
            radius: TicketMetrics.radius,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            foregroundDecoration: colors.isDark
                ? null
                : BoxDecoration(
                    borderRadius: TicketFrame.radius,
                    border: Border.all(
                      color: colors.ticketHairline,
                      width: 0.5,
                    ),
                  ),
            decoration: BoxDecoration(
              color: colors.ticketBody,
              borderRadius: TicketFrame.radius,
              boxShadow: colors.ticketShadow,
            ),
            child: Column(
              children: [
                for (final (index, step) in _steps.indexed)
                  _Step(
                    icon: step.icon,
                    title: step.title,
                    text: step.text,
                    divided: index > 0,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.title,
    required this.text,
    required this.divided,
  });

  static const double _side = 16;
  static const double _tile = 40;
  static const double _gap = 14;
  static const double _height = 62;

  final IconData icon;
  final String title;
  final String text;
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return MergeSemantics(
      child: Column(
        children: [
          if (divided)
            Container(
              height: 1,
              margin: const EdgeInsets.only(
                left: _side + _tile + _gap,
                right: _side,
              ),
              color: colors.ticketDivider,
            ),
          Container(
            constraints: BoxConstraints(minHeight: _height - (divided ? 1 : 0)),
            padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 8),
            child: Row(
              children: [
                _tileOf(colors),
                const SizedBox(width: _gap),
                Expanded(child: _texts(colors)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tileOf(AppThemeColors colors) => CustomPaint(
        foregroundPainter:
            TicketEdgePainter(color: colors.ticketEdge, radius: 13),
        child: Container(
          width: _tile,
          height: _tile,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(13)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors.ticketTile,
            ),
          ),
          child: Icon(icon, size: 22, color: colors.ticketTileInk),
        ),
      );

  Widget _texts(AppThemeColors colors) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: ticketSora(
              15,
              20,
              FontWeight.w700,
              colors.ticketInk,
              spacing: -0.3,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ticketSora(
              13,
              17,
              FontWeight.w400,
              colors.ticketMuted,
              spacing: -0.1,
            ),
          ),
        ],
      );
}
