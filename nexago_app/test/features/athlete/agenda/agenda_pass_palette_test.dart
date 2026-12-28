import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_palette.dart';

/// Razão de contraste WCAG entre [fg] (composto sobre [bg]) e [bg].
double _contrast(Color fg, Color bg) {
  final a = Color.alphaBlend(fg, bg).computeLuminance();
  final b = bg.computeLuminance();
  final (hi, lo) = a > b ? (a, b) : (b, a);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final kind in AthleteAgendaItemKind.values) {
    for (final style in AgendaPassStyle.values) {
      for (final isDark in [true, false]) {
        final theme = isDark ? 'escuro' : 'claro';
        test('${kind.name}, ${style.name}, tema $theme: tudo legível', () {
          final palette = agendaPassPalette(
            agendaPassKindColor(kind),
            style: style,
            isDark: isDark,
          );
          expect(palette.background.a, 1, reason: 'fundo opaco');
          // O fundo liso e as pontas do brilho, já compostas sobre ele.
          final surfaces = [
            palette.background,
            for (final c in palette.sheen?.colors ?? const <Color>[])
              Color.alphaBlend(c, palette.background),
          ];
          for (final surface in surfaces) {
            for (final (name, tone, minRatio) in [
              ('tinta', palette.ink, 4.5),
              ('secundário', palette.secondary, 4.5),
              // O destaque pinta a hora miúda da linha do dia, que o passe em
              // branco não tem: nele é só número gigante e ícone.
              (
                'destaque',
                palette.accent,
                style == AgendaPassStyle.blank ? 3.0 : 4.5,
              ),
            ]) {
              expect(
                _contrast(tone, surface),
                greaterThanOrEqualTo(minRatio),
                reason: '$name $tone sobre $surface',
              );
            }
          }
          expect(
            _contrast(palette.onAccent, palette.accent),
            greaterThanOrEqualTo(4.5),
            reason: 'iniciais na bolinha',
          );
        });
      }
    }
  }

  test('emitido é a cor cheia do tipo e não muda com o tema', () {
    for (final kind in AthleteAgendaItemKind.values) {
      final color = agendaPassKindColor(kind);
      final dark = agendaPassPalette(
        color,
        style: AgendaPassStyle.issued,
        isDark: true,
      );
      final light = agendaPassPalette(
        color,
        style: AgendaPassStyle.issued,
        isDark: false,
      );
      expect(dark.background, color);
      expect(light.background, color);
      expect(light.ink, dark.ink);
      expect(light.secondary, dark.secondary);
    }
  });

  test('só o passe em branco tem borda', () {
    for (final style in AgendaPassStyle.values) {
      final palette = agendaPassPalette(
        agendaPassKindColor(AthleteAgendaItemKind.rental),
        style: style,
        isDark: true,
      );
      expect(palette.border != null, style == AgendaPassStyle.blank);
    }
  });

  test('cada tipo tem ícone e cor próprios', () {
    const kinds = AthleteAgendaItemKind.values;
    expect(kinds.map(agendaPassKindIcon).toSet(), hasLength(kinds.length));
    expect(kinds.map(agendaPassKindColor).toSet(), hasLength(kinds.length));
  });
}
