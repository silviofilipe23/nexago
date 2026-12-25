import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_campaign_ended.dart';
import '../focus_palette.dart';
import 'focus_glyph.dart';
import 'focus_pass.dart';

/// Passe em tom apagado: sem jogo pela frente, nada na tela é laranja.
class FocusQuietPass extends StatelessWidget {
  const FocusQuietPass({
    super.key,
    required this.title,
    required this.child,
    this.kicker,
    this.accent = false,
  });

  final String title;
  final String? kicker;
  final Widget child;

  /// Canhoto laranja: o título conquistado é a única boa notícia sem jogo.
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return FocusPass(
      stubColor: accent ? AppColors.brand : AppColors.surfaceSheet,
      dashColor: accent ? AppColors.canvas : FocusPalette.dash,
      stubPadding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      bodyPadding: const EdgeInsets.all(20),
      stub: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (kicker case final text?) ...[
            FocusPassLabel(
              text,
              maxLines: 2,
              color: accent ? AppColors.canvas : AppColors.onSurfaceMuted,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Text(
            title,
            style: AppTypography.displayL.copyWith(
              color: accent ? AppColors.canvas : AppColors.onSurface,
            ),
          ),
        ],
      ),
      body: child,
    );
  }
}

/// Texto corrido no corpo de um passe.
class FocusPassText extends StatelessWidget {
  const FocusPassText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTypography.bodyM.copyWith(color: AppColors.onSurfaceMuted),
  );
}

/// A chave do mata-mata ainda está sendo montada: o passe existe, mas está
/// bloqueado, com o mesmo contorno das fases não liberadas da chave.
class FocusPendingPass extends StatelessWidget {
  const FocusPendingPass({super.key});

  @override
  Widget build(BuildContext context) {
    return FocusLockedPassBorder(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    ExcludeSemantics(
                      child: FocusGlyphIcon(
                        FocusGlyph.lock,
                        size: 24,
                        color: AppColors.onSurfaceMuted,
                      ),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(child: FocusPassLabel('MATA-MATA')),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Aguardando definição da chave',
                  style: AppTypography.displayL.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const FocusPerforation(color: FocusPalette.dash),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: FocusPassText(
              'Você já concluiu todos os jogos da fase de grupos. '
              'Agora estamos finalizando os confrontos e em breve '
              'os classificados serão definidos.',
            ),
          ),
        ],
      ),
    );
  }
}

/// Fim da campanha: eliminado no mata-mata ou sem classificação no grupo.
class FocusEliminatedPass extends StatelessWidget {
  const FocusEliminatedPass({
    super.key,
    required this.campaign,
    required this.isDoubleElimination,
  });

  final FocusCampaignSummary campaign;
  final bool isDoubleElimination;

  @override
  Widget build(BuildContext context) {
    return FocusQuietPass(
      kicker: isDoubleElimination
          ? 'FIM DE CAMPANHA · DUPLA ELIMINATÓRIA'
          : 'FIM DE CAMPANHA',
      title: 'JOGARAM COM ATITUDE.\nISSO JÁ É GRANDE.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sua dupla foi eliminada',
            style: AppTypography.titleM.copyWith(color: AppColors.onSurface),
          ),
          const SizedBox(height: AppSpacing.sm),
          const FocusPassText(
            'Nem todo caminho termina no pódio. '
            'O importante é continuar jogando.',
          ),
          const SizedBox(height: AppSpacing.xl),
          FocusCampaignStats(campaign: campaign),
        ],
      ),
    );
  }
}

/// V / D / colocação da campanha.
class FocusCampaignStats extends StatelessWidget {
  const FocusCampaignStats({
    super.key,
    required this.campaign,
    this.title = 'NOSSA CAMPANHA',
    this.rankCaption = 'NO GRUPO',
  });

  final FocusCampaignSummary campaign;
  final String title;

  /// Legenda da colocação, quando ela existe.
  final String rankCaption;

  @override
  Widget build(BuildContext context) {
    final rank = campaign.groupRank;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FocusPassLabel(title),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Stat(
                value: '${campaign.wins}',
                label: campaign.wins == 1 ? 'VITÓRIA' : 'VITÓRIAS',
                color: AppColors.win,
              ),
            ),
            Expanded(
              child: _Stat(
                value: '${campaign.losses}',
                label: campaign.losses == 1 ? 'DERROTA' : 'DERROTAS',
                color: FocusPalette.lossText,
              ),
            ),
            if (rank != null)
              Expanded(
                child: _Stat(
                  value: focusCampaignRankLabel(rank),
                  label: rankCaption,
                  color: AppColors.onSurface,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FocusBigNumber(
          value,
          height: 52,
          style: AppTypography.mono(
            fontSize: 44,
            fontWeight: FontWeight.w800,
            letterSpacing: -2,
            color: color,
          ),
        ),
        FittedBox(fit: BoxFit.scaleDown, child: FocusPassLabel(label)),
      ],
    ),
  );
}
