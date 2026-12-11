import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../../tournaments/domain/tournament_match.dart';
import '../../../domain/category_ops/category_ops_models.dart';
import '../../../domain/match_ops/schedule_grid_logic.dart';
import 'organizer_match_live_table_widgets.dart';

/// Um lado da partida no card da grade.
class ScheduleGridCardSide {
  const ScheduleGridCardSide({
    required this.label,
    required this.players,
    required this.pending,
  });

  factory ScheduleGridCardSide.fromTeam(LiveTableTeamData team, String teamId) {
    final players = [team.player1, if (team.rosterSize > 1) team.player2]
        .where((p) => p.name.trim().isNotEmpty || p.uid.trim().isNotEmpty)
        .toList();
    return ScheduleGridCardSide(
      label: team.label,
      players: players,
      pending: teamId.trim().isEmpty,
    );
  }

  final String label;
  final List<OrganizerCategoryPlayerInfo> players;

  /// Lado ainda não decidido ("Vencedor do jogo 12"): círculo tracejado no
  /// lugar dos rostos, como no portal.
  final bool pending;
}

/// Cor do card pelo status — a mesma regra do portal: agendada em amarelo,
/// encerrada em verde, ao vivo em vermelho.
Color scheduleGridStatusTone(
    BuildContext context, ScheduleGridMatchPhase phase) {
  final colors = context.themeColors;
  return switch (phase) {
    ScheduleGridMatchPhase.upcoming => colors.pending,
    ScheduleGridMatchPhase.finished => colors.win,
    ScheduleGridMatchPhase.live => colors.live,
  };
}

/// Bloco da partida na grade (`.og-agenda-block` do portal).
class ScheduleGridMatchCard extends StatelessWidget {
  const ScheduleGridMatchCard({
    super.key,
    required this.match,
    required this.phase,
    required this.timeRange,
    required this.sideA,
    required this.sideB,
    required this.metaParts,
    this.categoryName = '',
    this.categoryTone,
    this.isSaving = false,
    this.onTap,
  });

  final TournamentMatch match;
  final ScheduleGridMatchPhase phase;
  final String timeRange;
  final ScheduleGridCardSide sideA;
  final ScheduleGridCardSide sideB;

  /// `#12`, a fase e o placar, nessa ordem; vazios ficam de fora.
  final List<String> metaParts;

  /// Vazio quando o torneio tem uma categoria só (repetiria em todo card).
  final String categoryName;
  final Color? categoryTone;
  final bool isSaving;
  final VoidCallback? onTap;

  static const double radius = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tone = scheduleGridStatusTone(context, phase);
    final live = phase == ScheduleGridMatchPhase.live;
    final shape = BorderRadius.circular(radius);

    return Material(
      key: ValueKey('schedule-grid-card-${match.id}'),
      color: Color.alphaBlend(
        tone.withValues(alpha: 0.12),
        colors.surfaceRaised,
      ),
      borderRadius: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: shape,
                border: Border.all(
                  color: tone.withValues(alpha: live ? 0.4 : 0.35),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 3,
              child: ColoredBox(
                key: const ValueKey('schedule-grid-card-status-bar'),
                color: tone,
              ),
            ),
            ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 5, 10, 7),
                  child: _CardContent(
                    timeRange: timeRange,
                    live: live,
                    sideA: sideA,
                    sideB: sideB,
                    metaParts: metaParts,
                    categoryName: categoryName,
                    categoryTone: categoryTone,
                  ),
                ),
              ),
            ),
            if (isSaving)
              ColoredBox(
                color: colors.surfaceRaised.withValues(alpha: 0.72),
                child: const Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CardContent extends StatelessWidget {
  const _CardContent({
    required this.timeRange,
    required this.live,
    required this.sideA,
    required this.sideB,
    required this.metaParts,
    required this.categoryName,
    required this.categoryTone,
  });

  final String timeRange;
  final bool live;
  final ScheduleGridCardSide sideA;
  final ScheduleGridCardSide sideB;
  final List<String> metaParts;
  final String categoryName;
  final Color? categoryTone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final meta = metaParts.where((p) => p.trim().isNotEmpty).join(' · ');
    final showCategory = categoryName.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                timeRange,
                maxLines: 1,
                overflow: TextOverflow.clip,
                softWrap: false,
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                  height: 1.2,
                ),
              ),
            ),
            if (live) ...[
              const SizedBox(width: 6),
              const ScheduleGridLivePill(),
            ],
          ],
        ),
        const SizedBox(height: 3),
        ScheduleGridTeamRow(side: sideA),
        const SizedBox(height: 4),
        ScheduleGridTeamRow(side: sideB),
        const SizedBox(height: 3),
        Text.rich(
          TextSpan(
            children: [
              if (showCategory) ...[
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: categoryTone ?? colors.onSurfaceMuted,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                TextSpan(
                  text: meta.isEmpty ? categoryName : '$categoryName · ',
                  style: TextStyle(color: colors.onSurface),
                ),
              ],
              TextSpan(text: meta),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceMuted,
            height: 1.25,
          ),
        ),
      ],
    );
  }
}

/// Selo "AO VIVO" ao lado do horário.
class ScheduleGridLivePill extends StatelessWidget {
  const ScheduleGridLivePill({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: colors.live,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'AO VIVO',
        style: AppTypography.soraRegular(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: colors.white,
          letterSpacing: 0.36,
          height: 1.2,
        ),
      ),
    );
  }
}

/// Um lado da partida: rostos empilhados + nome da equipe (`og-agenda-team`).
class ScheduleGridTeamRow extends StatelessWidget {
  const ScheduleGridTeamRow({
    super.key,
    required this.side,
    this.faceSize = 20,
    this.fontSize = 12,
    this.fontWeight = FontWeight.w700,
    this.maxLines = 1,
  });

  final ScheduleGridCardSide side;
  final double faceSize;
  final double fontSize;
  final FontWeight fontWeight;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        if (side.pending || side.players.isEmpty)
          _PendingFace(size: faceSize)
        else
          ScheduleGridTeamFaces(players: side.players, size: faceSize),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            side.label,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: fontSize,
              fontWeight: side.pending ? FontWeight.w600 : fontWeight,
              color: side.pending ? colors.onSurfaceMuted : colors.onSurface,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }
}

class _PendingFace extends StatelessWidget {
  const _PendingFace({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: context.themeColors.onSurface.withValues(alpha: 0.16),
        ),
      ),
    );
  }
}

/// Rostos do elenco empilhados (`og-agenda-team`): cada um sobrepõe o
/// anterior em 34% do tamanho, com um anel na cor do fundo separando.
class ScheduleGridTeamFaces extends StatelessWidget {
  const ScheduleGridTeamFaces({
    super.key,
    required this.players,
    this.size = 20,
  });

  final List<OrganizerCategoryPlayerInfo> players;
  final double size;

  @override
  Widget build(BuildContext context) {
    final overlap = (size * 0.34).roundToDouble();
    final step = size - overlap;
    final count = players.length;
    return SizedBox(
      width: size + step * (count - 1),
      height: size,
      child: Stack(
        children: [
          // Primeiro rosto por cima, como no portal (z-index decrescente).
          for (var i = count - 1; i >= 0; i--)
            Positioned(
              left: step * i,
              child: _Face(player: players[i], size: size),
            ),
        ],
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.player, required this.size});

  final OrganizerCategoryPlayerInfo player;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final url = player.profilePhotoUrl.trim();
    final initials = Center(
      child: Text(
        player.name.trim().isEmpty ? '' : player.initials,
        style: AppTypography.soraRegular(
          fontSize: size * 0.4,
          fontWeight: FontWeight.w700,
          color: colors.onSurfaceMuted,
          height: 1,
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceSheet,
        border: Border.all(color: colors.surfaceCard, width: 1.5),
      ),
      child: ClipOval(
        child: url.isEmpty
            ? initials
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => initials,
                errorWidget: (_, __, ___) => initials,
              ),
      ),
    );
  }
}

/// Outro jogo de quem está na partida selecionada (`.og-agenda-block.related`
/// do portal): contorno tracejado de 2 px na cor do texto. É onde o horário
/// novo NÃO pode cair.
class ScheduleGridRelatedOutline extends StatelessWidget {
  const ScheduleGridRelatedOutline({
    super.key,
    required this.child,
    this.radius = ScheduleGridMatchCard.radius,
  });

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: ScheduleGridDashedOutlinePainter(
        color: context.themeColors.onSurface,
        radius: radius,
      ),
      child: child,
    );
  }
}

/// Retângulo arredondado tracejado, 1 px para dentro da borda
/// (`outline-offset: -1px`).
class ScheduleGridDashedOutlinePainter extends CustomPainter {
  const ScheduleGridDashedOutlinePainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  static const double strokeWidth = 2;
  static const double dash = 6;
  static const double gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(ScheduleGridDashedOutlinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
