import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/domain/registration_progress_logic.dart';
import 'athlete_home_surface.dart';

/// "Continue sua inscrição" da Início: um card por inscrição em andamento,
/// com a trilha Categoria → [Uniforme] → Dupla/Equipe → Pagamento em
/// segmentos (verde feito, amarelo o passo da vez), o botão do próximo passo
/// e o cancelamento quando não há pagamento.
class AthleteHomeRegistrationTracker extends StatelessWidget {
  const AthleteHomeRegistrationTracker({
    super.key,
    required this.items,
    required this.onContinue,
    required this.onCancel,
  });

  final List<RegistrationProgress> items;
  final void Function(RegistrationProgress item) onContinue;
  final void Function(RegistrationProgress item) onCancel;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AthleteHomeSectionTitle(
          title: items.length == 1
              ? 'Continue sua inscrição'
              : 'Continue suas inscrições',
        ),
        for (final item in items) ...[
          const SizedBox(height: 12),
          _TrackerCard(
            item: item,
            onContinue: () => onContinue(item),
            onCancel: item.canCancel ? () => onCancel(item) : null,
          ),
        ],
      ],
    );
  }
}

class _TrackerCard extends StatelessWidget {
  const _TrackerCard({
    required this.item,
    required this.onContinue,
    this.onCancel,
  });

  final RegistrationProgress item;
  final VoidCallback onContinue;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final steps = item.steps;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${item.tournamentName} · ${item.categoryName}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.ui(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${item.currentStep}/${item.totalSteps}',
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurfaceMuted,
                ),
              ),
            ],
          ),
          if (item.waitlist) ...[
            const SizedBox(height: 4),
            Text(
              'Lista de espera',
              style: AppTypography.ui(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.pending,
              ),
            ),
          ],
          const SizedBox(height: 14),
          _StepGrid(
            steps: steps,
            builder: (step) => Container(
              height: 6,
              decoration: BoxDecoration(
                color: _segmentColor(context, step.state),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _StepGrid(
            steps: steps,
            builder: (step) {
              final current = step.state == RegistrationStepState.current;
              return Text(
                step.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.ui(
                  fontSize: 11,
                  fontWeight: current ? FontWeight.w600 : FontWeight.w400,
                  color: current ? colors.pending : colors.onSurfaceMuted,
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _Button(
                  key: const Key('home-registration-continue'),
                  label: 'Continuar inscrição',
                  background: AppColors.brand,
                  foreground: AppColors.black,
                  bold: true,
                  onTap: onContinue,
                ),
              ),
              if (onCancel != null) ...[
                const SizedBox(width: 8),
                _Button(
                  key: const Key('home-registration-cancel'),
                  label: 'Cancelar',
                  background: Color.alphaBlend(
                    colors.onSurface.withValues(alpha: 0.06),
                    colors.surfaceRaised,
                  ),
                  foreground: colors.onSurfaceMuted,
                  onTap: onCancel!,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Color _segmentColor(BuildContext context, RegistrationStepState state) =>
      switch (state) {
        RegistrationStepState.done => context.themeColors.readableTone(
            AppColors.win,
          ),
        RegistrationStepState.current => context.themeColors.pending,
        _ => context.themeColors.onSurface.withValues(alpha: 0.12),
      };
}

/// Os passos em colunas iguais, com 4 de vão (os segmentos e os rótulos
/// alinham um embaixo do outro).
class _StepGrid extends StatelessWidget {
  const _StepGrid({required this.steps, required this.builder});

  final List<RegistrationProgressStep> steps;
  final Widget Function(RegistrationProgressStep step) builder;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(child: builder(steps[i])),
        ],
      ],
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.bold = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.ui(
              fontSize: 15,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}
