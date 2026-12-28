import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/agenda/athlete_agenda_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';

/// Emitido (cor cheia), usado (já acabou) e em branco (conta nova).
enum AgendaPassStyle { issued, used, blank }

/// As cores de um passe. [background] é sempre opaco: dá para medir contraste
/// e pintar o anel das bolinhas com ele.
class AgendaPassPalette {
  const AgendaPassPalette({
    required this.background,
    required this.sheen,
    required this.ink,
    required this.secondary,
    required this.accent,
    required this.onAccent,
    required this.track,
    required this.progress,
    required this.otherBlock,
    required this.perforation,
    this.border,
  });

  final Color background;

  /// Brilho do topo, pintado por cima de [background].
  final Gradient? sheen;
  final Color ink;
  final Color secondary;

  /// O número grande, o ícone do tipo e o bloco deste compromisso.
  final Color accent;

  /// Texto sobre [accent] (as iniciais nas bolinhas).
  final Color onAccent;

  /// Trilho da linha do dia; [progress] é o pedaço que já passou.
  final Color track;
  final Color progress;

  /// Bloco dos outros compromissos do mesmo dia.
  final Color otherBlock;
  final Color perforation;

  /// Só no passe em branco. O papel do passe desenha tracejada.
  final BoxBorder? border;
}

Color agendaPassKindColor(AthleteAgendaItemKind kind) => switch (kind) {
  AthleteAgendaItemKind.rental => athleteAgendaRentalAccent,
  AthleteAgendaItemKind.tournament => athleteAgendaTournamentAccent,
  AthleteAgendaItemKind.challenge => athleteAgendaChallengeAccent,
  AthleteAgendaItemKind.friendlyMatch => athleteAgendaFriendlyMatchAccent,
  AthleteAgendaItemKind.clubSession => athleteAgendaClubSessionAccent,
  AthleteAgendaItemKind.classSession => athleteAgendaClassSessionAccent,
};

IconData agendaPassKindIcon(AthleteAgendaItemKind kind) => switch (kind) {
  AthleteAgendaItemKind.rental => Icons.stadium_outlined,
  AthleteAgendaItemKind.tournament => Icons.emoji_events_outlined,
  AthleteAgendaItemKind.challenge => Icons.local_fire_department_outlined,
  AthleteAgendaItemKind.friendlyMatch => Icons.bolt_outlined,
  AthleteAgendaItemKind.clubSession => Icons.group_outlined,
  AthleteAgendaItemKind.classSession => Icons.school_outlined,
};

AgendaPassPalette agendaPassPalette(
  Color kindColor, {
  required AgendaPassStyle style,
  required bool isDark,
}) {
  if (style == AgendaPassStyle.issued) return _issuedPalette(kindColor);
  final blank = style == AgendaPassStyle.blank;
  return isDark
      ? _darkPalette(kindColor, blank: blank)
      : _lightPalette(kindColor, blank: blank);
}

const _printInk = Color(0xFF0A0A0A);

/// O brilho cai quase reto, um pouco para a direita (168° no desenho).
const _sheenBegin = Alignment(-0.2, -1);
const _sheenEnd = Alignment(0.2, 1);

/// Texto secundário sobre a cor cheia: o mesmo tom, quase preto.
Color _deepTone(Color kindColor) {
  if (kindColor == athleteAgendaRentalAccent) return const Color(0xFF0B2F52);
  if (kindColor == athleteAgendaClassSessionAccent) {
    return const Color(0xFF3A3F08);
  }
  if (kindColor == athleteAgendaTournamentAccent) {
    return const Color(0xFF1E1650);
  }
  if (kindColor == athleteAgendaClubSessionAccent) {
    return const Color(0xFF4A2C00);
  }
  if (kindColor == athleteAgendaFriendlyMatchAccent) {
    return const Color(0xFF06351A);
  }
  if (kindColor == athleteAgendaChallengeAccent) return const Color(0xFF4F0A25);
  return HSLColor.fromColor(kindColor).withLightness(0.13).toColor();
}

/// Vale igual nos dois temas: o passe emitido é papel impresso.
AgendaPassPalette _issuedPalette(Color kindColor) {
  final deep = _deepTone(kindColor);
  return AgendaPassPalette(
    background: kindColor,
    sheen: LinearGradient(
      begin: _sheenBegin,
      end: _sheenEnd,
      stops: const [0, 0.46],
      colors: [
        AppColors.white.withValues(alpha: 0.26),
        AppColors.white.withValues(alpha: 0),
      ],
    ),
    ink: _printInk,
    secondary: deep,
    accent: _printInk,
    onAccent: kindColor,
    track: _printInk.withValues(alpha: 0.15),
    progress: _printInk.withValues(alpha: 0.38),
    otherBlock: deep,
    perforation: _printInk.withValues(alpha: 0.34),
  );
}

AgendaPassPalette _darkPalette(Color kindColor, {required bool blank}) {
  final base = blank ? const Color(0xFF0E0E10) : const Color(0xFF111113);
  final background = _tint(kindColor, 0.09, base);
  return AgendaPassPalette(
    background: background,
    sheen: _tintSheen(_tint(kindColor, blank ? 0.3 : 0.2, base), background),
    ink: AppColors.onSurface,
    secondary: const Color(0xFFC2C2C9),
    accent: kindColor,
    onAccent: _printInk,
    track: AppColors.white.withValues(alpha: 0.1),
    progress: kindColor.withValues(alpha: 0.4),
    otherBlock: const Color(0xFF55555E),
    perforation: kindColor.withValues(alpha: 0.35),
    border: blank ? _blankBorder(kindColor) : null,
  );
}

AgendaPassPalette _lightPalette(Color kindColor, {required bool blank}) {
  const base = AppColors.white;
  final background = _tint(kindColor, blank ? 0.1 : 0.2, base);
  final top = _tint(kindColor, blank ? 0.28 : 0.34, base);
  final accent = _readableOn(top, kindColor);
  return AgendaPassPalette(
    background: background,
    sheen: _tintSheen(top, background),
    ink: AppColors.onSurfaceLight,
    secondary: const Color(0xFF4A4A50),
    accent: accent,
    onAccent: AppColors.white,
    track: _printInk.withValues(alpha: 0.1),
    progress: accent.withValues(alpha: 0.4),
    otherBlock: const Color(0xFF8E8E96),
    perforation: accent.withValues(alpha: 0.4),
    border: blank ? _blankBorder(accent) : null,
  );
}

Color _tint(Color kindColor, double alpha, Color base) =>
    Color.alphaBlend(kindColor.withValues(alpha: alpha), base);

LinearGradient _tintSheen(Color top, Color bottom) => LinearGradient(
  begin: _sheenBegin,
  end: _sheenEnd,
  stops: const [0, 0.75],
  colors: [top, bottom],
);

Border _blankBorder(Color color) =>
    Border.all(color: color.withValues(alpha: 0.55), width: 1.5);

/// A cor do tipo escurecida só o bastante para virar texto sobre [surface].
Color _readableOn(Color surface, Color kindColor) {
  const minRatio = 4.6;
  const steps = 20;
  final deep = _deepTone(kindColor);
  final surfaceLuminance = surface.computeLuminance() + 0.05;
  for (var i = 0; i < steps; i++) {
    final tone = Color.lerp(kindColor, deep, i / steps) ?? deep;
    if (surfaceLuminance / (tone.computeLuminance() + 0.05) >= minRatio) {
      return tone;
    }
  }
  return deep;
}
