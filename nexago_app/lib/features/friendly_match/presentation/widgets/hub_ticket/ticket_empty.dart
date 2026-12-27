import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_balanced_text.dart';
import 'ticket_buttons.dart';
import 'ticket_faces.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_shape.dart';
import 'ticket_stub.dart';

export 'ticket_steps.dart' show InviteHowItWorks;

/// Bilhete em branco de um grupo sem itens: a frase do grupo ("Bora jogar?"),
/// o texto de apoio e, fora do Histórico, o convite a encontrar atletas
/// ([onFindAthletes]).
class InviteEmptyTicket extends StatelessWidget {
  const InviteEmptyTicket({
    super.key,
    required this.group,
    this.onFindAthletes,
  });

  static const double _glowWidth = 260;

  final InviteHubGroup group;
  final VoidCallback? onFindAthletes;

  @override
  Widget build(BuildContext context) {
    final copy = _EmptyCopy.of(group);
    return TicketTextScale(
      child: TicketFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TicketStubPaper(
              glow: TicketGlow.empty,
              glowWidth: _glowWidth,
              padding: const EdgeInsets.fromLTRB(
                TicketMetrics.side,
                15,
                TicketMetrics.side,
                20,
              ),
              child: _EmptyStub(copy: copy),
            ),
            TicketBodyPaper(
              padding: const EdgeInsets.fromLTRB(
                TicketMetrics.side,
                20,
                TicketMetrics.side,
                TicketMetrics.side,
              ),
              child: group == InviteHubGroup.history
                  ? _Hint(text: copy.hint)
                  : _FindSomeone(hint: copy.hint, onTap: onFindAthletes),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _Copy = ({
  IconData icon,
  String title,
  String phrase,
  String text,
  String hint,
});

abstract final class _EmptyCopy {
  static _Copy of(InviteHubGroup group) => switch (group) {
        InviteHubGroup.received => (
            icon: Icons.inbox_rounded,
            title: 'Nenhum convite por aqui',
            phrase: 'Bora jogar?',
            text: 'Quando alguém te chamar para jogar, o convite aparece aqui.',
            hint: 'Não precisa esperar: encontre um atleta do seu nível.',
          ),
        InviteHubGroup.sent => (
            icon: Icons.send_rounded,
            title: 'Nenhum convite enviado',
            phrase: 'Chame alguém',
            text: 'Encontre um atleta do seu nível e chame para jogar.',
            hint: 'Você escolhe o dia, a hora e a arena.',
          ),
        InviteHubGroup.games => (
            icon: Icons.event_available_rounded,
            title: 'Nenhum jogo marcado',
            phrase: 'Quadra livre',
            text:
                'Convites aceitos viram jogos e aparecem aqui e na sua agenda.',
            hint: 'Chame alguém para o seu próximo jogo.',
          ),
        InviteHubGroup.history => (
            icon: Icons.history_rounded,
            title: 'Sem histórico ainda',
            phrase: 'Dia de estreia',
            text: 'Seus jogos concluídos ficam registrados aqui.',
            hint: 'O primeiro entra assim que você jogar.',
          ),
      };
}

class _EmptyStub extends StatelessWidget {
  const _EmptyStub({required this.copy});

  final _Copy copy;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 24),
          child: TicketStatusLine(
            icon: copy.icon,
            label: copy.title,
            color: colors.ticketSoft,
          ),
        ),
        const SizedBox(height: 7),
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: TicketHeroText(copy.phrase),
          ),
        ),
        const SizedBox(height: 8),
        TicketBalancedText(
          copy.text,
          style: ticketSora(15, 22, FontWeight.w400, colors.ticketSoft),
        ),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => TicketBalancedText(
        text,
        style: ticketSora(
          14,
          20,
          FontWeight.w400,
          context.themeColors.ticketSoft,
        ),
      );
}

class _FindSomeone extends StatelessWidget {
  const _FindSomeone({required this.hint, required this.onTap});

  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ExcludeSemantics(child: _YouPlusOne()),
              const SizedBox(width: 14),
              Expanded(child: _Hint(text: hint)),
            ],
          ),
          const SizedBox(height: TicketMetrics.side),
          _FindAthletesButton(onTap: onTap),
        ],
      );
}

/// "Você" e, do lado, o lugar vago de quem vai jogar junto.
class _YouPlusOne extends StatelessWidget {
  const _YouPlusOne();

  static const double _disc = 48;
  static const double _overlap = 7;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      width: _disc * 2 - _overlap,
      height: _disc,
      child: Stack(
        children: [
          Positioned(
            right: 0,
            child: CustomPaint(
              painter: _EmptySeat(
                fill: colors.ticketSeat,
                dash: colors.ticketSeatDash,
              ),
              child: SizedBox.square(
                dimension: _disc,
                child: Icon(
                  Icons.add_rounded,
                  size: 22,
                  color: colors.ticketSoft,
                ),
              ),
            ),
          ),
          TicketDisc(
            size: _disc,
            colors: colors.ticketViewerFace,
            ring: false,
            child: const TicketDiscText(
              'Você',
              size: 13,
              color: TicketFaceTint.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySeat extends CustomPainter {
  const _EmptySeat({required this.fill, required this.dash});

  static const double _stroke = 1.5;
  static const int _dashes = 28;

  /// Parte de cada passo que é traço.
  static const double _dashShare = 0.62;

  final Color fill;
  final Color dash;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Offset.zero & size;
    canvas.drawOval(circle, Paint()..color = fill);
    const step = 2 * math.pi / _dashes;
    final paint = Paint()
      ..color = dash
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(
        circle.deflate(_stroke / 2),
        step * i,
        step * _dashShare,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_EmptySeat old) => old.fill != fill || old.dash != dash;
}

class _FindAthletesButton extends StatelessWidget {
  const _FindAthletesButton({required this.onTap});

  static const String _label = 'Encontrar atletas';
  static const double _height = 60;
  static const double _disc = 44;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TicketButtonShell(
        label: _label,
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: TicketEdgePainter(
            color: TicketSolid.brandEdge,
            radius: AppRadii.pill,
          ),
          child: Container(
            height: _height,
            padding: const EdgeInsets.only(left: 22, right: 8),
            decoration: ticketBrandFill(TicketSolid.brandLift),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ticketSora(
                      16,
                      21,
                      FontWeight.w700,
                      TicketSolid.onBrand,
                      spacing: -0.3,
                    ),
                  ),
                ),
                Container(
                  width: _disc,
                  height: _disc,
                  decoration: const BoxDecoration(
                    color: TicketSolid.onBrand,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person_search_rounded,
                    size: 23,
                    color: TicketSolid.brand.first,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
