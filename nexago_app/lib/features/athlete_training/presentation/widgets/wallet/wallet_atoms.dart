import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/domain/agenda/class_story.dart'
    show classStoryInitials;
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/class_wallet.dart';
import 'wallet_glyph.dart';
import 'wallet_look.dart';

/// Botão do canhoto: cheio na cor de [fill] ou só com contorno.
class WalletButton extends StatelessWidget {
  const WalletButton({
    super.key,
    required this.label,
    required this.onTap,
    this.fill,
    this.ink = WalletLook.ink,
    this.glyph,
    this.height = 52,
    this.textSize = 15,
    this.semantics,
  });

  final String label;
  final VoidCallback onTap;
  final Color? fill;
  final Color ink;
  final WalletGlyph? glyph;
  final double height;
  final double textSize;

  /// O que o leitor de tela diz, quando [label] sozinho não basta.
  final String? semantics;

  static const double _radius = 16;

  @override
  Widget build(BuildContext context) {
    final shape = glyph;
    final solid = fill;
    return SumulaPressable(
      label: semantics ?? label,
      radius: _radius,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: height),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: solid,
          borderRadius: BorderRadius.circular(_radius),
          border: solid == null
              ? Border.all(color: ink.withValues(alpha: 0.32), width: 1.5)
              : null,
          boxShadow: solid == null || solid == WalletLook.ink
              ? null
              : [
                  BoxShadow(
                    color: Color.lerp(
                      solid,
                      AppColors.black,
                      0.35,
                    )!.withValues(alpha: 0.3),
                    offset: const Offset(0, 6),
                    blurRadius: 16,
                  ),
                ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (shape != null) ...[
                WalletIcon(shape, size: 20, color: ink, stroke: 2.8),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: ClassTicketText.sora(textSize, color: ink, line: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// As iniciais do professor num disco.
class WalletAvatar extends StatelessWidget {
  const WalletAvatar({
    super.key,
    required this.name,
    required this.fill,
    required this.ink,
  });

  final String name;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    width: WalletLook.avatar,
    height: WalletLook.avatar,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
    child: Text(
      classStoryInitials(name),
      textScaler: TextScaler.noScaling,
      style: ClassTicketText.sora(12, color: ink).copyWith(fontSize: 12),
    ),
  );
}

/// A etiqueta de estado: a forma, o ícone e o texto dizem, não só a cor.
class WalletTag extends StatelessWidget {
  const WalletTag({
    super.key,
    required this.label,
    required this.glyph,
    required this.ink,
    this.fill,
    this.outline,
    this.radius = 99,
    this.isDense = false,
  });

  /// "Reposição", na aula que entrou no lugar de outra.
  const WalletTag.makeup({super.key, this.isDense = false})
    : label = 'Reposição',
      glyph = WalletGlyph.swap,
      ink = WalletLook.ink,
      fill = WalletLook.light,
      outline = null,
      radius = 6;

  /// O estado de [ticket], curto o bastante para a borda do ingresso.
  factory WalletTag.of(WalletTicket ticket, {required bool isRoomy}) {
    final paper = WalletPaperLook.of(ticket.paper);
    final glyph = walletPhaseGlyph(ticket.phase);
    WalletTag tag(
      String label, {
      WalletGlyph? icon,
      Color? fill,
      Color? ink,
      double radius = 99,
    }) => WalletTag(
      label: label,
      glyph: icon ?? glyph,
      ink: ink ?? paper.ink,
      fill: fill,
      outline: fill == null ? paper.ink.withValues(alpha: 0.5) : null,
      radius: radius,
    );
    const on = WalletLook.ink;
    return switch (ticket.phase) {
      WalletPhase.checkIn => tag(
        'Check-in aberto',
        fill: AppColors.brand,
        ink: on,
      ),
      WalletPhase.checkedIn => tag('Check-in', fill: AppColors.win, ink: on),
      WalletPhase.going => tag('Vou', fill: AppColors.win, ink: on),
      WalletPhase.notGoing when ticket.hasCredit => tag(
        '1 crédito',
        icon: WalletGlyph.plus,
        fill: WalletLook.credit,
        ink: on,
        radius: 6,
      ),
      WalletPhase.notGoing => tag('Não vou'),
      _ when ticket.training.locationChanged => tag(
        isRoomy ? 'Local diferente' : 'Outro local',
        icon: WalletGlyph.pin,
        fill: WalletLook.warn,
        ink: on,
        radius: 4,
      ),
      WalletPhase.awaiting => tag('A confirmar'),
      WalletPhase.waiting => tag('Aguardando'),
      WalletPhase.settled => tag(walletStateLabel(ticket.training)),
    };
  }

  final String label;
  final WalletGlyph glyph;
  final Color ink;
  final Color? fill;
  final Color? outline;
  final double radius;

  /// Na lista, mais baixa.
  final bool isDense;

  @override
  Widget build(BuildContext context) {
    final line = outline;
    return Container(
      constraints: BoxConstraints(minHeight: isDense ? 22 : 26),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: isDense ? 2 : 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: line == null ? null : Border.all(color: line, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WalletIcon(glyph, size: 14, color: ink, stroke: 2.8),
          const SizedBox(width: 5),
          Text(label, style: ClassTicketText.sora(12, color: ink, line: 16)),
        ],
      ),
    );
  }
}

/// A aula numa frase, para o leitor de tela.
String walletSpoken(WalletTicket ticket, String todayKey) {
  final t = ticket.training;
  return [
    walletDay(t.dateKey, todayKey, withMonth: true),
    t.startTime,
    trainingHeadline(t),
    if (t.isMakeup) 'Reposição',
    if (!t.isPrivate && t.professorName.trim().isNotEmpty)
      'professor ${t.professorName.trim()}',
    t.placeLabel,
    ticket.band,
    if (t.locationChanged) 'Local diferente nesta aula',
  ].where((s) => s.isNotEmpty).join(', ');
}

/// "Vôlei Intermediário A · Bruno".
String walletLine(TrainingSession t, {bool withPlace = false}) => [
  t.title,
  withPlace && t.arenaName.isNotEmpty
      ? t.arenaName
      : trainingFirstName(t.professorName),
].where((s) => s.trim().isNotEmpty).join(' · ');
