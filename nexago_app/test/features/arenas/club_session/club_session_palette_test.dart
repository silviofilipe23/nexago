import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/club_session/club_session_palette.dart';

import '../../../core/theme/state_tone_contrast.dart';

// Cada texto da tela contra o pior fundo em que ele cai, nos dois temas.

void main() {
  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('texto a 4,5:1 no tema $name', (tester) async {
      late ClubSessionPalette palette;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              palette = ClubSessionPalette.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      final p = palette;

      void legible(String what, Color ink, Iterable<Color> grounds,
          {double at = 4.5}) {
        for (final ground in grounds) {
          expect(
            contrastRatio(ink, ground),
            greaterThanOrEqualTo(at),
            reason: '$what sobre $ground',
          );
        }
      }

      Color over(Color glow, Color ground) => Color.alphaBlend(glow, ground);
      final sheet = [p.sheetTop, p.sheetBottom];
      final lit = [
        ...sheet,
        for (final glow in [p.glowJoin, p.glowIn, ...p.glowFull])
          over(glow, p.sheetTop),
      ];
      final dock = [
        over(p.dockGlass, p.sheetBottom),
        over(p.dockGlass, p.dockVeil),
      ];

      legible('título', p.ink, lit);
      legible('vagas', p.softInk, lit);
      legible('poucas vagas', p.brandText, [
        ...sheet,
        over(p.glowJoin, p.sheetTop),
      ]);
      legible('descrição', p.softInk, sheet);
      legible('aviso', p.muted, sheet);
      legible('nome', p.slotLabel, sheet);
      legible('Livre', p.freeLabel, sheet);
      // "/16" tem 25 px em negrito: texto grande, 3:1.
      legible('capacidade', p.slotNumber, lit, at: 3);
      // A primeira fileira fica a meio caminho da luz: chega 40% dela.
      legible('número da vaga', p.slotNumber, [
        ...sheet,
        for (final glow in [p.glowJoin, p.glowIn, ...p.glowFull])
          over(glow.withValues(alpha: glow.a * 0.4), p.sheetTop),
      ]);
      legible('Você', p.win, [
        for (final s in sheet) over(AppColors.win.withValues(alpha: 0.2), s),
      ]);
      legible('Aguardando PIX', p.pending, sheet);
      legible('Sua vaga', p.brandText, sheet);
      legible('ícone da vaga', p.wellMark, [p.well], at: 3);

      for (final tone in [
        ...ClubSessionPalette.tokens,
        ClubSessionPalette.myToken,
      ]) {
        legible('inicial', ClubSessionPalette.tokenInk, [tone]);
      }
      legible('selo na lista', ClubSessionPalette.onInBadge, [
        ClubSessionPalette.inBadge,
      ]);
      legible('selo cheia e sair', p.onDanger, [p.dangerFill]);
      legible('check', ClubSessionPalette.onWin, [AppColors.win]);
      legible('relógio', ClubSessionPalette.onPending, [AppColors.pending]);
      legible('balão', ClubSessionPalette.balloonSoft, [
        ClubSessionPalette.balloon,
      ]);

      legible('preço', p.ink, dock);
      legible('legenda do preço', p.dockCaption, dock);
      legible('botão', ClubSessionPalette.onCta, ClubSessionPalette.cta);
      legible('sem ação', p.onSunken, [
        for (final d in dock) over(p.sunken, d),
      ]);
      legible('sair da lista', p.onDanger, [
        for (final d in dock) over(p.quietButton, d),
      ]);

      final leave = [p.leaveTop, p.leaveBottom];
      legible('folha: texto', p.softInk, leave);
      legible('folha: prazo', p.muted, [p.leaveInset]);
      legible('folha: voltar', p.ink, [p.leaveBack]);
      legible(
        'faixa',
        p.ink,
        [for (final s in sheet) over(p.live.withValues(alpha: 0.12), s)],
      );
      legible(
        'capa',
        ClubSessionStageColors.softInk,
        [ClubSessionStageColors.ground],
      );
      legible(
        'arena na capa',
        ClubSessionStageColors.eyebrow,
        [ClubSessionStageColors.ground],
      );
    });
  }
}
