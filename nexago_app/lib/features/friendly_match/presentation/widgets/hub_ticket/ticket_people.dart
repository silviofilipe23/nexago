import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_balanced_text.dart';
import 'ticket_faces.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_rank.dart';

/// Abaixo desta largura (telas de 320) a pilha mostra um rosto a menos, para
/// sobrar espaço para o texto ao lado.
const double _narrowBody = 280;

int _maxFaces(double width) => width < _narrowBody ? 3 : 4;

/// Rostos, nomes, objetivo e compatibilidade.
class TicketPeopleRow extends StatelessWidget {
  const TicketPeopleRow({super.key, required this.view});

  static const double _oneFace = 46;
  static const double _stackedFace = 42;
  static const double _gap = 12;

  /// Em tela estreita, rosto e vãos cedem para o esporte caber inteiro.
  static const double _tightGap = 8;

  final InviteTicketView view;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final stacked = view.faces.length > 1;
          final narrow = constraints.maxWidth < _narrowBody;
          final gap = narrow ? _tightGap : _gap;
          return Row(
            children: [
              if (view.faces.isNotEmpty) ...[
                TicketFaces(
                  faces: view.faces,
                  size: stacked || narrow ? _stackedFace : _oneFace,
                  maxFaces: _maxFaces(constraints.maxWidth),
                ),
                SizedBox(width: gap),
              ],
              Expanded(child: _Names(view: view, stacked: stacked)),
              if (view.compatibility case final compatibility?) ...[
                SizedBox(width: gap),
                _Compatibility(value: compatibility),
              ],
            ],
          );
        },
      );
}

class _Names extends StatelessWidget {
  const _Names({required this.view, required this.stacked});

  final InviteTicketView view;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                view.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ticketSora(
                  stacked ? 17 : 19,
                  23,
                  FontWeight.w700,
                  colors.ticketInk,
                  spacing: -0.4,
                ),
              ),
            ),
            if (view.rankHolderUid case final uid?) TicketRank(uid: uid),
          ],
        ),
        const SizedBox(height: 1),
        TicketBalancedText(
          view.subtitle,
          // Em tela estreita quebra: cortar esconderia o esporte.
          maxLines: 2,
          style: ticketSora(
            13,
            18,
            FontWeight.w400,
            colors.ticketMuted,
            spacing: 0,
          ),
        ),
      ],
    );
  }
}

/// "94%" com o raio, e "compatível" embaixo.
class _Compatibility extends StatelessWidget {
  const _Compatibility({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt_rounded, size: 17, color: colors.ticketAmber),
            const SizedBox(width: 1),
            Text(
              '$value%',
              style: ticketMono(
                16,
                21,
                FontWeight.w700,
                colors.ticketAmber,
                spacing: -0.6,
              ),
            ),
          ],
        ),
        Text(
          'compatível',
          style: ticketSora(
            11,
            15,
            FontWeight.w400,
            colors.ticketMuted,
            spacing: 0,
          ),
        ),
      ],
    );
  }
}

/// As vagas do grupo vistas por um convidado. Depois de aceitar, valem as de
/// [accepted], que já contam quem olha.
class TicketSlotsRow extends StatelessWidget {
  const TicketSlotsRow({super.key, required this.view, required this.accepted});

  static const double _face = 38;

  final InviteTicketView view;
  final InviteTicketAccepted? accepted;

  @override
  Widget build(BuildContext context) {
    final after = accepted;
    final updated = after != null && after.slotFaces.isNotEmpty;
    final faces = updated ? after.slotFaces : view.slotFaces;
    if (faces.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            TicketFaces(
              faces: faces,
              size: _face,
              maxFaces: _maxFaces(constraints.maxWidth),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: _SlotsText(
                headline: updated ? after.slotsHeadline : view.slotsHeadline,
                detail: updated ? after.slotsDetail : view.slotsDetail,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlotsText extends StatelessWidget {
  const _SlotsText({required this.headline, required this.detail});

  final String? headline;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (headline case final headline?)
          Text(
            headline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ticketSora(14, 19, FontWeight.w700, colors.ticketInk),
          ),
        if (detail case final detail?)
          TicketBalancedText(
            detail,
            // Quem vai jogar é o que decide a resposta: quebra antes de cortar.
            maxLines: 2,
            style: ticketSora(
              13,
              18,
              FontWeight.w400,
              colors.ticketMuted,
              spacing: -0.1,
            ),
          ),
      ],
    );
  }
}
