import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_pressable.dart';
import 'ticket_shape.dart';

/// Pílula do bilhete. [TicketPill.brand] é o laranja que destrava o jogo;
/// [TicketPill.neutral], o secundário; [TicketPill.info], a sugestão.
class TicketPill extends StatelessWidget {
  const TicketPill.brand({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.iconColor,
  }) : _look = _PillLook.brand;

  const TicketPill.neutral({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.iconColor,
  }) : _look = _PillLook.neutral;

  const TicketPill.info({super.key, required this.label, required this.onTap})
      : _look = _PillLook.info,
        icon = null,
        iconColor = null;

  final String label;

  /// Nulo trava o botão: apaga um pouco, sem mudar o tamanho.
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? iconColor;
  final _PillLook _look;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return TicketButtonShell(
      label: label,
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: TicketEdgePainter(
          color: _look.edge(colors),
          radius: AppRadii.pill,
        ),
        child: Container(
          height: _look.height,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: _look.decoration(colors),
          child: Center(
            // A sugestão tem a largura do texto; as outras enchem a linha.
            widthFactor: _look == _PillLook.info ? 1 : null,
            child: _content(colors),
          ),
        ),
      ),
    );
  }

  Widget _content(AppThemeColors colors) {
    final ink = _look.ink(colors);
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style:
          ticketSora(_look.fontSize, 20, FontWeight.w700, ink, spacing: -0.3),
    );
    final icon = this.icon;
    if (icon == null) return FittedBox(fit: BoxFit.scaleDown, child: text);
    // Com ícone o texto pode levar um nome: corta o nome em vez de encolher.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: iconColor ?? ink),
        const SizedBox(width: 8),
        Flexible(child: text),
      ],
    );
  }
}

enum _PillLook {
  brand,
  neutral,
  info;

  double get height => this == info ? 44 : TicketMetrics.buttonHeight;
  double get fontSize => this == info ? 13 : 15;

  Color ink(AppThemeColors colors) => switch (this) {
        brand => TicketSolid.onBrand,
        neutral => colors.ticketInk,
        info => colors.ticketInfoInk,
      };

  Color edge(AppThemeColors colors) => switch (this) {
        brand => TicketSolid.brandEdge,
        neutral => colors.ticketNeutralEdge,
        info => Colors.transparent,
      };

  BoxDecoration decoration(AppThemeColors colors) => switch (this) {
        brand => ticketBrandFill(TicketSolid.brandLift),
        neutral => BoxDecoration(
            color: colors.ticketNeutralButton,
            borderRadius: AppRadii.pillAll,
          ),
        info => BoxDecoration(
            color: colors.ticketInfoButton,
            borderRadius: AppRadii.pillAll,
          ),
      };
}

/// Laranja cheio, com o degradê do desenho.
BoxDecoration ticketBrandFill(List<BoxShadow> lift) => BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: TicketSolid.brand,
        stops: [0, 0.55],
      ),
      borderRadius: AppRadii.pillAll,
      boxShadow: lift,
    );

/// O que todo botão do bilhete tem: um nó próprio na leitura de tela, a
/// resposta ao toque e o apagado de quando está travado.
class TicketButtonShell extends StatelessWidget {
  const TicketButtonShell({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
  });

  static const double _lockedOpacity = 0.5;

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        enabled: onTap != null,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: AnimatedOpacity(
          opacity: onTap == null ? _lockedOpacity : 1,
          duration: TicketMotion.of(context, TicketMotion.fadeTime),
          child: TicketPressable(
            onTap: onTap,
            highlightRadius: AppRadii.pillAll,
            child: child,
          ),
        ),
      );
}

/// Recusar e Aceitar convite, na proporção do desenho.
class TicketRespondRow extends StatelessWidget {
  const TicketRespondRow({
    super.key,
    required this.onAccept,
    required this.onDecline,
  });

  // 1 para 1,75.
  static const int _declineShare = 4;
  static const int _acceptShare = 7;

  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            flex: _declineShare,
            child: TicketPill.neutral(label: 'Recusar', onTap: onDecline),
          ),
          const SizedBox(width: 9),
          Expanded(
            flex: _acceptShare,
            child: TicketPill.brand(label: 'Aceitar convite', onTap: onAccept),
          ),
        ],
      );
}

/// O botão único do bilhete: repor vaga, check-in ou avaliar.
class TicketActionButton extends StatelessWidget {
  const TicketActionButton({
    super.key,
    required this.action,
    required this.onTap,
  });

  final InviteTicketAction action;
  final VoidCallback? onTap;

  IconData get _icon => switch (action.kind) {
        InviteTicketActionKind.fillSlot => Icons.person_add_alt_1_rounded,
        InviteTicketActionKind.checkIn => Icons.where_to_vote_rounded,
        InviteTicketActionKind.review => Icons.star_rounded,
      };

  @override
  Widget build(BuildContext context) => action.isPrimary
      ? TicketPill.brand(label: action.label, icon: _icon, onTap: onTap)
      : TicketPill.neutral(
          label: action.label,
          icon: _icon,
          iconColor: context.themeColors.ticketAmber,
          onTap: onTap,
        );
}
