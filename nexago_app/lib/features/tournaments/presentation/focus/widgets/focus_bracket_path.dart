import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../focus_palette.dart';
import 'focus_duo.dart';
import 'focus_glyph.dart';
import 'focus_pass.dart';

/// Um lado do confronto no passe da chave.
typedef FocusBracketSideView = ({
  List<TournamentMatchCardPlayerViewModel> players,
  String name,
});

/// O passe laranja da chave: a próxima partida de mata-mata do atleta.
class FocusBracketPass extends StatelessWidget {
  const FocusBracketPass({
    super.key,
    required this.phase,
    required this.time,
    required this.mine,
    required this.rival,
    required this.onOpenMatch,
    this.day,
    this.court,
    this.live = false,
  });

  final String phase;

  /// `null` sem horário marcado.
  final String? time;

  /// "Dom 28/12", quando a partida não é hoje.
  final String? day;

  /// "1", "Central". `null` sem quadra marcada.
  final String? court;
  final bool live;
  final FocusBracketSideView mine;
  final FocusBracketSideView rival;
  final VoidCallback onOpenMatch;

  @override
  Widget build(BuildContext context) {
    final court = this.court;
    final time = this.time;
    return FocusPass(
      semanticLabel: 'Sua próxima partida no mata-mata',
      stubPadding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      bodyPadding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      stub: Semantics(
        button: true,
        label: [
          phase,
          if (live) 'ao vivo',
          ?day,
          time ?? 'horário a definir',
          if (court != null) 'quadra $court',
          'ver partida',
        ].join(', '),
        excludeSemantics: true,
        onTap: onOpenMatch,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpenMatch,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: FocusPassLabel(
                      [
                        phase,
                        if (live) 'Ao vivo' else ?day,
                      ].join(' · ').toUpperCase(),
                      color: AppColors.canvas,
                      maxLines: 2,
                    ),
                  ),
                  if (court != null) ...[
                    const SizedBox(width: AppSpacing.md),
                    const FocusPassLabel('QUADRA', color: AppColors.canvas),
                  ],
                ],
              ),
              Row(
                children: [
                  Expanded(
                    // Quadra numerada é estreita: a largura fica com a hora. A
                    // que tem nome precisa de espaço para não virar miniatura.
                    flex: court != null && court.length > 2 ? 3 : 8,
                    child: FocusBigNumber(
                      time ?? 'A definir',
                      height: 72,
                      style: time != null
                          ? _number.copyWith(letterSpacing: -4)
                          : AppTypography.soraRegular(
                              fontSize: 40,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                              height: 1,
                              color: AppColors.canvas,
                            ),
                    ),
                  ),
                  if (court != null) ...[
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 2,
                      child: FocusBigNumber(
                        court,
                        height: 72,
                        alignment: Alignment.centerRight,
                        style: _number,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
      body: FocusBracketFaceOff(mine: mine, rival: rival),
    );
  }

  static final TextStyle _number = AppTypography.mono(
    fontSize: 64,
    fontWeight: FontWeight.w800,
    height: 72 / 64,
    color: AppColors.canvas,
  );
}

/// As duas duplas frente a frente, a do atleta sempre à esquerda.
class FocusBracketFaceOff extends StatelessWidget {
  const FocusBracketFaceOff({
    super.key,
    required this.mine,
    required this.rival,
  });

  final FocusBracketSideView mine;
  final FocusBracketSideView rival;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: FocusDuo(
          players: mine.players,
          name: mine.name,
          isMe: true,
          fontSize: 14,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 20, AppSpacing.sm, 0),
        child: ExcludeSemantics(
          child: Text(
            'vs',
            style: AppTypography.mono(
              fontSize: 12,
              color: AppColors.onSurfaceMuted,
            ),
          ),
        ),
      ),
      Expanded(
        child: FocusDuo(
          players: rival.players,
          name: rival.name,
          isMe: false,
          alignEnd: true,
          fontSize: 14,
        ),
      ),
    ],
  );
}

/// Uma fase do caminho ainda bloqueada, com o seu trecho do trilho.
///
/// O trilho é um só: cada fase desenha o pedaço que a liga à de cima e desce
/// até a borda dela, então ele acompanha qualquer altura que o texto pedir.
class FocusBracketLockedStep extends StatelessWidget {
  const FocusBracketLockedStep({
    super.key,
    required this.title,
    required this.subtitle,
    this.time,
    this.linkedAbove = true,
    this.solidLink = false,
    this.isLast = false,
  });

  /// Respiro entre um passe e outro, que o trilho atravessa.
  static const double gap = 12;

  final String title;
  final String subtitle;
  final String? time;
  final bool linkedAbove;

  /// Trecho cheio: o que sai do passe laranja, o próximo a ser destravado.
  final bool solidLink;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, gap, AppSpacing.sm, 0),
      child: MergeSemantics(
        child: CustomPaint(
          painter: _LockedStepPainter(
            linkedAbove: linkedAbove,
            solidLink: solidLink,
            isLast: isLast,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg + 1,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Semantics(
                    label: 'Bloqueada',
                    child: const FocusGlyphIcon(
                      FocusGlyph.lock,
                      size: _LockedStepPainter.lockSize,
                      strokeWidth: 1.75,
                      color: AppColors.onSurfaceMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.soraRegular(
                            fontSize: 15,
                            height: 1.25,
                            color: FocusPalette.avatarMate,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyS.copyWith(
                            height: 1.3,
                            color: AppColors.onSurfaceMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (time case final time?) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      time,
                      maxLines: 1,
                      style: AppTypography.mono(
                        fontSize: 20,
                        color: FocusPalette.avatarMate,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LockedStepPainter extends CustomPainter {
  const _LockedStepPainter({
    required this.linkedAbove,
    required this.solidLink,
    required this.isLast,
  });

  static const double lockSize = 20;
  static const double _railX = AppSpacing.lg + 1 + lockSize / 2;
  static const double _lockClearance = 4;

  final bool linkedAbove;
  final bool solidLink;
  final bool isLast;

  @override
  void paint(Canvas canvas, Size size) {
    final box = AppRadii.lgAll.toRRect((Offset.zero & size).deflate(0.75));
    canvas.drawRRect(box, Paint()..color = AppColors.surfaceCard);
    final border = Paint()
      ..color = FocusPalette.dash
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in (Path()..addRRect(box)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 5), border);
      }
    }

    final rail = Paint()
      ..color = AppColors.white.withValues(alpha: 0.18)
      ..strokeWidth = 2;
    void link(double from, double to, {required bool solid}) {
      if (solid) {
        canvas.drawLine(Offset(_railX, from), Offset(_railX, to), rail);
        return;
      }
      for (var y = from; y < to; y += 8) {
        canvas.drawLine(
          Offset(_railX, y),
          Offset(_railX, y + 5 > to ? to : y + 5),
          rail,
        );
      }
    }

    final middle = size.height / 2;
    const reach = lockSize / 2 + _lockClearance;
    if (linkedAbove) {
      link(-FocusBracketLockedStep.gap, middle - reach, solid: solidLink);
    }
    if (!isLast) link(middle + reach, size.height, solid: false);
  }

  @override
  bool shouldRepaint(_LockedStepPainter old) =>
      old.linkedAbove != linkedAbove ||
      old.solidLink != solidLink ||
      old.isLast != isLast;
}

/// O cadeado diz "falta você conquistar": quem já passou leva o check, e quem só
/// espera os outros não leva nada.
enum FocusLockedPassIcon { lock, check, none }

/// Passe tracejado para quando a chave ainda não tem o que mostrar ao atleta.
class FocusBracketLockedPass extends StatelessWidget {
  const FocusBracketLockedPass({
    super.key,
    required this.title,
    required this.message,
    this.icon = FocusLockedPassIcon.lock,
  });

  final String title;
  final String message;
  final FocusLockedPassIcon icon;

  @override
  Widget build(BuildContext context) => FocusLockedPassBorder(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (icon != FocusLockedPassIcon.none) ...[
                    ExcludeSemantics(
                      child: icon == FocusLockedPassIcon.check
                          ? const Icon(
                              Icons.check_rounded,
                              size: 24,
                              color: AppColors.win,
                            )
                          : const FocusGlyphIcon(
                              FocusGlyph.lock,
                              size: 24,
                              color: AppColors.onSurfaceMuted,
                            ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  const Expanded(child: FocusPassLabel('MATA-MATA')),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                title,
                style: AppTypography.displayL.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
            ],
          ),
        ),
        const FocusPerforation(color: FocusPalette.dash),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl - 4),
          child: Text(
            message,
            style: AppTypography.bodyM.copyWith(
              color: AppColors.onSurfaceMuted,
            ),
          ),
        ),
      ],
    ),
  );
}
