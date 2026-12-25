import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/nexa_skeleton.dart';
import '../../domain/ranking_display_helpers.dart';
import '../../domain/ranking_list_models.dart';
import '../../domain/ranking_movement.dart';
import 'ranking_movement_indicator.dart';
import 'ranking_podium.dart' show RankingAvatarGroup;
import 'ranking_pressable.dart';

/// A luz do palco: fica atrás de tudo, inclusive da barra de status.
class RankingStageGlow extends StatelessWidget {
  const RankingStageGlow({super.key});

  static const _radius = 220.0;
  static const _centerY = 160.0;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _GlowPainter(
            AppColors.brand.withValues(
              alpha: context.themeColors.isDark ? 0.12 : 0.14,
            ),
          ),
        ),
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Rect.fromCircle(
      center: Offset(size.width / 2, RankingStageGlow._centerY),
      radius: RankingStageGlow._radius,
    );
    canvas.drawRect(
      circle,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(circle),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.color != color;
}

/// O palco: os três primeiros num pódio de borda a borda. Degrau sem dono
/// fica no lugar, vazio — o pódio não muda de forma com 1 ou 2 no ranking.
class RankingStage extends StatelessWidget {
  const RankingStage({
    super.key,
    required this.entries,
    required this.changeOf,
    this.loading = false,
    this.onEntryTap,
  });

  /// Altura do palco; os últimos [sheetOverlap] ficam sob a folha.
  static const height = 328.0;
  static const sheetOverlap = 25.0;

  /// Quanto a folha sobe até encaixar sob a barra.
  static const travel = height - sheetOverlap;

  /// Escala máxima de texto: o palco tem altura fixa. O nome de quem passar
  /// disso segue inteiro no leitor de tela.
  static const _maxTextScale = 1.3;

  static const _maxWidth = 480.0;

  /// Os três primeiros, em qualquer ordem.
  final List<RankingListEntry> entries;
  final RankingStageChange Function(RankingListEntry entry) changeOf;
  final bool loading;
  final ValueChanged<RankingListEntry>? onEntryTap;

  Widget _slot(_StepSpec spec) {
    final entry = entries.where((e) => e.rank == spec.rank).firstOrNull;
    final tap = onEntryTap;
    return _StageStep(
      spec: spec,
      entry: entry,
      change: entry == null ? null : changeOf(entry),
      loading: loading,
      onTap: entry == null || tap == null || entry.entityId.trim().isEmpty
          ? null
          : () => tap(entry),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 128, child: _slot(_StepSpec.second)),
              Expanded(flex: 134, child: _slot(_StepSpec.first)),
              Expanded(flex: 128, child: _slot(_StepSpec.third)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Medidas de cada degrau. [top] é onde o bloco começa dentro do palco.
enum _StepSpec {
  first(rank: 1, top: 164, ledge: 12, avatar: 96, nameSize: 16, pointsSize: 22),
  second(rank: 2, top: 200, ledge: 10, avatar: 64, nameSize: 14, pointsSize: 16),
  third(rank: 3, top: 220, ledge: 10, avatar: 64, nameSize: 14, pointsSize: 16);

  const _StepSpec({
    required this.rank,
    required this.top,
    required this.ledge,
    required this.avatar,
    required this.nameSize,
    required this.pointsSize,
  });

  final int rank;
  final double top;
  final double ledge;
  final double avatar;
  final double nameSize;
  final double pointsSize;

  bool get isFirst => rank == 1;
}

class _StageStep extends StatelessWidget {
  const _StageStep({
    required this.spec,
    required this.entry,
    required this.change,
    required this.loading,
    required this.onTap,
  });

  final _StepSpec spec;
  final RankingListEntry? entry;
  final RankingStageChange? change;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final entry = this.entry;
    final step = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: spec.top,
          child: entry != null
              ? _StagePerson(spec: spec, entry: entry, change: change!)
              : loading
                  ? _StagePersonSkeleton(spec: spec)
                  : null,
        ),
        Expanded(child: _StageBlock(spec: spec)),
      ],
    );
    if (entry == null) return ExcludeSemantics(child: step);
    return RankingPressable(
      semanticLabel: [
        '${entry.rank}º lugar: ${entry.displayName}'
            '${entry.isCurrentUser ? ', você' : ''}',
        '${formatRankingPoints(entry.points)} pontos',
        if (rankingStageChangeSpoken(change!) case final spoken?) spoken,
      ].join(', '),
      order: spec.rank.toDouble(),
      onTap: onTap,
      child: step,
    );
  }
}

/// Avatar, nome e pontos, apoiados no degrau. O avatar é quem cede quando o
/// nome quebra em duas linhas ou a fonte do sistema cresce.
class _StagePerson extends StatelessWidget {
  const _StagePerson({
    required this.spec,
    required this.entry,
    required this.change,
  });

  final _StepSpec spec;
  final RankingListEntry entry;
  final RankingStageChange change;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: EdgeInsets.fromLTRB(4, 0, 4, spec.isFirst ? 10 : AppSpacing.sm),
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => Align(
                alignment: Alignment.bottomCenter,
                child: _avatar(math.min(spec.avatar, box.maxHeight)),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            entry.displayName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.soraRegular(
              fontSize: spec.nameSize,
              color: colors.onSurface,
              height: spec.isFirst ? 20 / 16 : 18 / 14,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatRankingPoints(entry.points),
                  style: AppTypography.soraRegular(
                    fontSize: spec.pointsSize,
                    fontWeight: FontWeight.w800,
                    color: spec.isFirst ? colors.brandText : colors.onSurface,
                    height: spec.isFirst ? 28 / 22 : 20 / 16,
                    letterSpacing: spec.isFirst ? -0.4 : null,
                  ),
                ),
                if ((change.movement ?? 0) != 0) ...[
                  const SizedBox(width: AppSpacing.sm),
                  RankingMovementIndicator(change: change, showSteady: false),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar(double size) {
    // Dupla: dois rostos lado a lado não cabem num anel redondo.
    if (entry.isTeam) {
      return RankingAvatarGroup(
        entry: entry,
        size: spec.isFirst ? size * 0.8 : size * 0.94,
      );
    }
    if (!spec.isFirst) return RankingAvatarGroup(entry: entry, size: size);
    const ring = 3.0;
    const gap = 4.0;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(gap),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.brand, width: ring),
      ),
      child: RankingAvatarGroup(
        entry: entry,
        size: math.max(0, size - 2 * (ring + gap)),
      ),
    );
  }
}

class _StagePersonSkeleton extends StatelessWidget {
  const _StagePersonSkeleton({required this.spec});

  final _StepSpec spec;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          NexaSkeleton.circle(size: spec.avatar),
          const SizedBox(height: AppSpacing.sm),
          const NexaSkeleton(width: 72, height: 12),
          const SizedBox(height: AppSpacing.sm),
          const NexaSkeleton(width: 48),
        ],
      ),
    );
  }
}

class _StageBlock extends StatelessWidget {
  const _StageBlock({required this.spec});

  /// O bloco desce além do palco: ao puxar a lista, a folha descobre mais
  /// degrau, não o vazio embaixo dele.
  static const _bleed = 600.0;

  final _StepSpec spec;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: spec.ledge,
          left: 0,
          right: 0,
          bottom: -_bleed,
          child: ColoredBox(
            color: spec.isFirst ? colors.surfaceRaised : colors.surfaceCard,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: spec.ledge,
          child: spec.isFirst
              ? const ClipPath(
                  clipper: _LedgeClipper(),
                  child: ColoredBox(color: AppColors.brand),
                )
              : ColoredBox(color: colors.surfaceSheet),
        ),
        Positioned(
          top: spec.ledge + (spec.isFirst ? AppSpacing.lg : AppSpacing.sm),
          left: 0,
          right: 0,
          child: Text(
            '${spec.rank}',
            textAlign: TextAlign.center,
            // Cenário, não leitura: a posição já vai no rótulo do degrau.
            textScaler: TextScaler.noScaling,
            style: AppTypography.mono(
              fontSize: 56,
              fontWeight: FontWeight.w800,
              color: spec.isFirst ? colors.brandText : colors.onSurfaceMuted,
              height: 60 / 56,
            ),
          ),
        ),
      ],
    );
  }
}

/// Tampo do 1º degrau em perspectiva: mais estreito atrás.
class _LedgeClipper extends CustomClipper<Path> {
  const _LedgeClipper();

  static const _slant = 8.0;

  @override
  Path getClip(Size size) => Path()
    ..moveTo(_slant, 0)
    ..lineTo(size.width - _slant, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_LedgeClipper old) => false;
}
