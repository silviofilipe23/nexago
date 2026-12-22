import 'package:flutter/material.dart';

import '../../../arena/presentation/widgets/arena_dashboard_tokens.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

/// Pulso compartilhado para skeletons do perfil do atleta.
class AthleteProfileSkeletonPulse extends StatefulWidget {
  const AthleteProfileSkeletonPulse({super.key, required this.builder});

  final Widget Function(BuildContext context, double pulse) builder;

  @override
  State<AthleteProfileSkeletonPulse> createState() =>
      _AthleteProfileSkeletonPulseState();
}

class _AthleteProfileSkeletonPulseState extends State<AthleteProfileSkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final pulse = Curves.easeInOut.transform(_controller.value);
        return widget.builder(context, pulse);
      },
    );
  }
}

class ProfileShimmerBox extends StatelessWidget {
  const ProfileShimmerBox({
    super.key,
    required this.width,
    required this.height,
    required this.pulse,
    this.borderRadius = 8,
  });

  final double width;
  final double height;
  final double pulse;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final base = context.themeColors.onSurfaceMuted.withValues(alpha: 0.1);
    final highlight = context.themeColors.onSurfaceMuted.withValues(alpha: 0.2);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Color.lerp(base, highlight, pulse),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// Skeleton da seção Histórico (2 cards compactos).
class AthleteProfileHistorySkeleton extends StatelessWidget {
  const AthleteProfileHistorySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AthleteProfileSkeletonPulse(
      builder: (context, pulse) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < 2; i++) ...[
              if (i > 0) SizedBox(height: 8),
              _HistoryRowSkeleton(pulse: pulse),
            ],
          ],
        );
      },
    );
  }
}

class _HistoryRowSkeleton extends StatelessWidget {
  const _HistoryRowSkeleton({required this.pulse});

  final double pulse;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ArenaDashboardTokens.cardDecoration(
        context,
        color: context.themeColors.surfaceRaised.withValues(alpha: 0.75),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ProfileShimmerBox(width: 40, height: 40, pulse: pulse),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return ProfileShimmerBox(
                        width: constraints.maxWidth * 0.85,
                        height: 12,
                        pulse: pulse,
                      );
                    },
                  ),
                  SizedBox(height: 8),
                  ProfileShimmerBox(width: 120, height: 10, pulse: pulse),
                ],
              ),
            ),
            SizedBox(width: 8),
            ProfileShimmerBox(width: 36, height: 14, pulse: pulse),
          ],
        ),
      ),
    );
  }
}
