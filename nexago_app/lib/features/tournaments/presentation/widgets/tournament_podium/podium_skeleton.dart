import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'podium_stage_metrics.dart';
import 'podium_top_bar.dart';

/// Carregando no formato da tela: topo, os três degraus e o começo do painel.
/// O voltar já funciona.
class PodiumSkeleton extends StatelessWidget {
  const PodiumSkeleton({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    // O bloco de skeleton pulsa sempre; parado quando o aparelho pede menos
    // movimento.
    return TickerMode(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: SingleChildScrollView(
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        child: NexaContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: MediaQuery.viewPaddingOf(context).top),
              SizedBox(
                height: PodiumTopBar.contentHeight,
                child: _TopBar(onBack: onBack),
              ),
              Semantics(
                label: 'Carregando',
                child: const ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [_Steps(), _Panel()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  static const double _buttonSize = 44;

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Row(
        children: [
          SpotlightGlassButton(
            icon: Icons.arrow_back_rounded,
            semanticLabel: 'Voltar',
            onTap: onBack,
            onPhoto: context.themeColors.isDark,
            size: _buttonSize,
          ),
          const SizedBox(width: AppSpacing.md),
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NexaSkeleton(width: 172, height: 20),
              SizedBox(height: AppSpacing.xs),
              NexaSkeleton(width: 208, height: 12),
            ],
          ),
        ],
      ),
    );
  }
}

/// A silhueta do palco inteiro de uma dupla, na ordem 2º, 1º, 3º.
class _Steps extends StatelessWidget {
  const _Steps();

  static const double _gap = 2;

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: PodiumStageMetrics.fullTeam - PodiumStageMetrics.topBarReserve,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: _gap,
        children: [
          Expanded(flex: 124, child: _Step(height: 154, avatar: 48)),
          Expanded(flex: 142, child: _Step(height: 208, avatar: 60)),
          Expanded(flex: 124, child: _Step(height: 108, avatar: 48)),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.height, required this.avatar});

  final double height;
  final double avatar;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const NexaSkeleton(width: 80, height: 12),
        const SizedBox(height: AppSpacing.sm),
        const NexaSkeleton(width: 64, height: 12),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            NexaSkeleton.circle(size: avatar),
            NexaSkeleton.circle(size: avatar),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        NexaSkeleton(
          width: double.infinity,
          height: height,
          radius: BorderRadius.zero,
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.xl,
        AppSpacing.screenH,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              NexaSkeleton(width: 180, height: 24),
              NexaSkeleton(width: 76, height: 24),
            ],
          ),
          SizedBox(height: AppSpacing.sm),
          NexaSkeleton(width: 124, height: 12),
          SizedBox(height: AppSpacing.lg),
          NexaSkeleton(
            width: double.infinity,
            height: 100,
            radius: AppRadii.lgAll,
          ),
          SizedBox(height: AppSpacing.xl),
          NexaSkeleton(width: 96),
          SizedBox(height: AppSpacing.md),
          NexaSkeleton(width: double.infinity, height: 60),
        ],
      ),
    );
  }
}
