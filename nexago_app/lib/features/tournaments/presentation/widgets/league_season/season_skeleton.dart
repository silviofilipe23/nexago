import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import 'season_style.dart';

/// Carregando no formato da tela: a barra, o trilho, um cartão e a faixa do
/// ranking no pé.
class SeasonSkeleton extends StatelessWidget {
  const SeasonSkeleton({super.key});

  static const double _minTop = 14;
  static const double _maxCardWidth = 480;

  /// O trilho (560) mais as margens.
  static const double _maxRailWidth = 600;

  @override
  Widget build(BuildContext context) {
    final top = math.max(MediaQuery.viewPaddingOf(context).top, _minTop);
    return Semantics(
      label: 'Carregando a liga',
      child: ExcludeSemantics(
        child: TickerMode(
          enabled: !MediaQuery.disableAnimationsOf(context),
          child: Column(
            children: [
              SizedBox(height: top),
              const _BarSkeleton(),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxRailWidth),
                child: const _RailSkeleton(),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxCardWidth),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24),
                      child: _CardSkeleton(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const _StripSkeleton(),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarSkeleton extends StatelessWidget {
  const _BarSkeleton();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: SeasonStyle.minTap,
    child: Row(
      children: [
        SizedBox(width: 60),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NexaSkeleton(width: 152),
              SizedBox(height: 8),
              NexaSkeleton(width: 196, height: 10),
            ],
          ),
        ),
      ],
    ),
  );
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton();

  static const int _discs = 7;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: SizedBox(
      height: 60,
      child: Row(
        children: [
          for (var i = 0; i < _discs; i++)
            const Expanded(
              child: Column(
                children: [
                  SizedBox(height: 2),
                  NexaSkeleton.circle(size: 36),
                  SizedBox(height: 8),
                  NexaSkeleton(width: 22, height: 10),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) => Material(
    color: context.themeColors.surfaceRaised,
    borderRadius: AppRadii.xlAll,
    clipBehavior: Clip.antiAlias,
    child: const SizedBox.expand(
      child: Padding(
        padding: EdgeInsets.all(SeasonStyle.cardPadding),
        // Tela baixa corta o esqueleto em vez de estourar.
        child: SingleChildScrollView(
          physics: NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NexaSkeleton(width: 72, height: 18),
              SizedBox(height: 28),
              NexaSkeleton(width: 136, height: 96, radius: AppRadii.lgAll),
              SizedBox(height: 28),
              NexaSkeleton(width: 240, height: 24),
              SizedBox(height: 12),
              NexaSkeleton(width: 176, height: 12),
              SizedBox(height: 8),
              NexaSkeleton(width: 152, height: 12),
              SizedBox(height: 32),
              NexaSkeleton(width: 168, height: 16),
              SizedBox(height: 12),
              NexaSkeleton(height: 12, radius: AppRadii.pillAll),
              SizedBox(height: 32),
              NexaSkeleton(height: 12),
              SizedBox(height: 8),
              NexaSkeleton(width: 220, height: 12),
              SizedBox(height: 32),
              NexaSkeleton(height: 56, radius: AppRadii.pillAll),
            ],
          ),
        ),
      ),
    ),
  );
}

class _StripSkeleton extends StatelessWidget {
  const _StripSkeleton();

  /// A faixa recolhida do ranking.
  static const double _height = 96;

  @override
  Widget build(BuildContext context) => Container(
    height: _height + MediaQuery.viewPaddingOf(context).bottom,
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
    alignment: Alignment.topLeft,
    decoration: BoxDecoration(
      color: context.themeColors.surfaceSheet,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.xl),
      ),
    ),
    child: const Row(
      children: [
        NexaSkeleton(width: 40, height: 40),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              NexaSkeleton(width: 176, height: 10),
              SizedBox(height: 8),
              NexaSkeleton(width: 148),
            ],
          ),
        ),
      ],
    ),
  );
}
