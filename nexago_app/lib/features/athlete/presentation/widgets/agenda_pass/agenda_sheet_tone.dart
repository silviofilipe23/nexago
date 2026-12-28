import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import '../agenda/agenda_card_decoration.dart';
import 'agenda_pass_palette.dart';
import 'agenda_sheet_labels.dart';

/// Cores e ícones da folha da Agenda nos dois temas.
class AgendaSheetTones {
  const AgendaSheetTones(this.colors);

  factory AgendaSheetTones.of(BuildContext context) =>
      AgendaSheetTones(context.themeColors);

  final AppThemeColors colors;

  Color get background => colors.surfaceSheet;
  Color get ink => colors.onSurface;

  /// Texto de apoio. O `onSurfaceMuted` puro dá 4,3:1 na folha clara; puxado
  /// para o `onSurface` passa de 5:1 nos dois temas.
  Color get secondary =>
      Color.lerp(colors.onSurfaceMuted, colors.onSurface, 0.2)!;

  Color get hairline => ink.withValues(alpha: 0.08);

  /// Botão discreto e cartões sobre a folha.
  Color get raised => ink.withValues(alpha: colors.isDark ? 0.12 : 0.09);
  Color get card => colors.isDark
      ? ink.withValues(alpha: 0.05)
      : colors.white.withValues(alpha: 0.6);

  /// Cor do tipo para ícone e texto: a pastel no escuro, escurecida no claro.
  Color kindInk(AthleteAgendaItemKind kind) =>
      agendaCardAccent(agendaSheetKindColor(kind), isDark: colors.isDark);

  Color kindTile(AthleteAgendaItemKind kind) =>
      agendaSheetKindColor(kind).withValues(alpha: colors.isDark ? 0.15 : 0.26);

  Color status(AgendaSheetTone tone, AthleteAgendaItemKind kind) =>
      switch (tone) {
        AgendaSheetTone.positive => colors.win,
        AgendaSheetTone.negative => colors.live,
        AgendaSheetTone.pending => colors.pending,
        AgendaSheetTone.kind => kindInk(kind),
        AgendaSheetTone.muted => secondary,
      };
}

/// Cor e ícone do tipo: os mesmos do passe.
Color agendaSheetKindColor(AthleteAgendaItemKind kind) =>
    agendaPassKindColor(kind);

IconData agendaSheetKindIcon(AthleteAgendaItemKind kind) =>
    agendaPassKindIcon(kind);

/// Quadradinho com o ícone do tipo; apagado na linha cancelada.
class AgendaSheetKindTile extends StatelessWidget {
  const AgendaSheetKindTile({
    super.key,
    required this.kind,
    required this.size,
    this.isMuted = false,
  });

  final AthleteAgendaItemKind kind;
  final double size;
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    return AgendaSheetIconTile(
      icon: agendaSheetKindIcon(kind),
      size: size,
      color: isMuted ? tones.secondary : tones.kindInk(kind),
      background: isMuted ? tones.hairline : tones.kindTile(kind),
    );
  }
}

class AgendaSheetIconTile extends StatelessWidget {
  const AgendaSheetIconTile({
    super.key,
    required this.icon,
    required this.size,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final double size;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(size / 3),
    ),
    child: Icon(icon, size: size * 0.55, color: color),
  );
}
