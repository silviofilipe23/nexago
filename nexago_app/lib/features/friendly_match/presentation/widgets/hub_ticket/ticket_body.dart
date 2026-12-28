import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_buttons.dart';
import 'ticket_confirmed.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_people.dart';
import 'ticket_shape.dart';

/// Corpo do bilhete: pessoas, recado, vagas, nota e ações.
///
/// [confirm] vai de 0 (os botões) a 1 (a confirmação no lugar deles): o que
/// sai dobra enquanto o painel abre. [stamp] é o carimbo do painel.
class TicketBody extends StatelessWidget {
  const TicketBody({
    super.key,
    required this.view,
    required this.accepted,
    required this.confirm,
    required this.stamp,
    required this.locked,
    this.onAccept,
    this.onDecline,
    this.onAlternative,
    this.onAction,
  });

  final InviteTicketView view;

  /// Presente só depois de aceitar.
  final InviteTicketAccepted? accepted;
  final Animation<double> confirm;
  final Animation<double> stamp;

  /// Uma ação está rodando: nada responde.
  final bool locked;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onAlternative;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final panel = view.accepted;
    return TicketBodyPaper(
      padding: const EdgeInsets.symmetric(
        horizontal: TicketMetrics.side,
        vertical: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(child: TicketPeopleRow(view: view)),
          if (view.message case final message?)
            TicketFold(
              closing: confirm,
              child: ExcludeSemantics(child: _Message(text: message)),
            ),
          ExcludeSemantics(
            child: TicketSlotsRow(view: view, accepted: accepted),
          ),
          if (view.noteStrong != null || view.noteRest != null)
            ExcludeSemantics(
              child: _Note(strong: view.noteStrong, rest: view.noteRest),
            ),
          TicketFold(closing: confirm, child: _actions()),
          if (panel != null)
            TicketFold(
              opening: confirm,
              child: Padding(
                padding: const EdgeInsets.only(top: TicketMetrics.actionGap),
                child: TicketConfirmedPanel(accepted: panel, stamp: stamp),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (view.alternative case final alternative?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _Alternative(
                alternative: alternative,
                onTap: locked ? null : onAlternative,
              ),
            ),
          if (view.canRespond)
            Padding(
              padding: const EdgeInsets.only(top: TicketMetrics.actionGap),
              child: TicketRespondRow(
                onAccept: locked ? null : onAccept,
                onDecline: locked ? null : onDecline,
              ),
            ),
          if (view.action case final action?)
            Padding(
              padding: const EdgeInsets.only(top: TicketMetrics.actionGap),
              child: TicketActionButton(
                action: action,
                onTap: locked ? null : onAction,
              ),
            ),
        ],
      );
}

/// Recado de quem chamou, em balão de uma linha.
class _Message extends StatelessWidget {
  const _Message({required this.text});

  static const Radius _tail = Radius.circular(6);
  static const Radius _round = Radius.circular(17);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: colors.ticketMessage,
        borderRadius: const BorderRadius.only(
          topLeft: _tail,
          topRight: _round,
          bottomLeft: _round,
          bottomRight: _round,
        ),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ticketSora(14, 19, FontWeight.w400, colors.ticketMessageInk),
      ),
    );
  }
}

/// "Faltam 2 vagas. Rafa não respondeu."
class _Note extends StatelessWidget {
  const _Note({required this.strong, required this.rest});

  final String? strong;
  final String? rest;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.only(top: 11),
      child: Text.rich(
        TextSpan(
          children: [
            if (strong case final strong?)
              TextSpan(
                text: rest == null ? strong : '$strong ',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: colors.ticketInk,
                ),
              ),
            if (rest case final rest?) TextSpan(text: rest),
          ],
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: ticketSora(14, 19, FontWeight.w400, colors.ticketSoft),
      ),
    );
  }
}

/// "Também pode dom 10:00", com o botão que sugere esse horário.
class _Alternative extends StatelessWidget {
  const _Alternative({required this.alternative, required this.onTap});

  final InviteTicketAlternative alternative;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Expanded(
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alternative.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: ticketSora(14, 19, FontWeight.w700, colors.ticketInk),
                ),
                Text(
                  alternative.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ticketSora(
                    13,
                    18,
                    FontWeight.w400,
                    colors.ticketMuted,
                    spacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        TicketPill.info(label: alternative.buttonLabel, onTap: onTap),
      ],
    );
  }
}
