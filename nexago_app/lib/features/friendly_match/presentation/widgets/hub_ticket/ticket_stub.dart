import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_shape.dart';

/// Ícone de cada estado do contrato.
IconData ticketStatusIcon(InviteTicketStatusIcon icon) => switch (icon) {
      InviteTicketStatusIcon.clock => Icons.schedule_rounded,
      InviteTicketStatusIcon.hourglass => Icons.hourglass_top_rounded,
      InviteTicketStatusIcon.declined => Icons.cancel_rounded,
      InviteTicketStatusIcon.checkCircle => Icons.check_circle_rounded,
      InviteTicketStatusIcon.checkIn => Icons.where_to_vote_rounded,
      InviteTicketStatusIcon.star => Icons.star_rounded,
    };

/// Canhoto: estado, dia e hora grandes, local e data. Com [accepted], o tom
/// passa a confirmado e o prazo some.
class TicketStub extends StatelessWidget {
  const TicketStub({super.key, required this.view, this.accepted});

  final InviteTicketView view;
  final InviteTicketAccepted? accepted;

  @override
  Widget build(BuildContext context) => TicketStubPaper(
        glow: accepted == null
            ? TicketGlow.of(view.tone)
            : TicketGlow.justConfirmed,
        child: ExcludeSemantics(
          child: Column(
            children: [
              _StatusRow(view: view, accepted: accepted),
              const SizedBox(height: 7),
              _WhenRow(day: view.dayLabel, time: view.timeLabel),
              const SizedBox(height: 3),
              _WhereRow(view: view),
            ],
          ),
        ),
      );
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.view, required this.accepted});

  static const double _height = 24;

  final InviteTicketView view;
  final InviteTicketAccepted? accepted;

  @override
  Widget build(BuildContext context) {
    final accepted = this.accepted;
    final urgency = accepted == null ? view.urgency : null;
    final sideNote = accepted == null ? view.sideNote : null;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: _height),
      // Sem espaço para os dois, a nota desce: o prazo nunca é cortado.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          TicketStatusLine(
            icon: accepted == null
                ? ticketStatusIcon(view.statusIcon)
                : Icons.check_circle_rounded,
            label: accepted?.statusLabel ?? view.statusLabel,
            color: context.themeColors.ticketTone(
              accepted == null ? view.tone : InviteTicketTone.confirmed,
            ),
          ),
          if (urgency != null)
            _UrgencyBadge(label: urgency)
          else if (sideNote != null)
            Text(
              sideNote,
              maxLines: 1,
              style: ticketMono(
                12,
                18,
                FontWeight.w600,
                context.themeColors.ticketSoft,
              ),
            ),
        ],
      ),
    );
  }
}

/// Ícone e frase de estado. Vale também para o título do vazio.
class TicketStatusLine extends StatelessWidget {
  const TicketStatusLine({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ticketSora(13, 18, FontWeight.w600, color, spacing: -0.1),
          ),
        ),
      ],
    );
  }
}

class _UrgencyBadge extends StatelessWidget {
  const _UrgencyBadge({required this.label});

  static const double _height = 24;

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        height: _height,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: const BoxDecoration(
          color: TicketSolid.urgency,
          borderRadius: AppRadii.pillAll,
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            maxLines: 1,
            style: ticketMono(
              12,
              16,
              FontWeight.w700,
              TicketSolid.onUrgency,
              spacing: -0.2,
            ),
          ),
        ),
      );
}

/// Dia e hora, um em cada ponta. Se não couberem, encolhem juntos.
class _WhenRow extends StatelessWidget {
  const _WhenRow({required this.day, required this.time});

  static const double _minGap = 12;

  final String day;
  final String time;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TicketHeroText(day),
                const SizedBox(width: _minGap),
                TicketHeroText(time, tabular: true),
              ],
            ),
          ),
        ),
      );
}

/// O texto maior do bilhete: dia, hora e a frase do vazio.
class TicketHeroText extends StatelessWidget {
  const TicketHeroText(this.text, {super.key, this.tabular = false});

  final String text;
  final bool tabular;

  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: 1,
        style: ticketSora(
          41,
          48,
          FontWeight.w800,
          context.themeColors.ticketHero,
          spacing: -2,
          tabular: tabular,
        ).copyWith(wordSpacing: 4),
      );
}

class _WhereRow extends StatelessWidget {
  const _WhereRow({required this.view});

  final InviteTicketView view;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = view.placeUndefined ? colors.ticketSoft : colors.ticketInk;
    return Row(
      children: [
        Icon(Icons.place_rounded, size: 18, color: ink),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            view.placeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ticketSora(15, 20, FontWeight.w600, ink),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          view.dateLabel,
          maxLines: 1,
          style: ticketMono(13, 20, FontWeight.w600, colors.ticketSoft),
        ),
      ],
    );
  }
}
