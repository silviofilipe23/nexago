import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_bracket_trail.dart';
import '../../../domain/tournament_match_card_row.dart';
import '../tournament_match_card_premium_skin.dart';
import 'trail_labels.dart';
import 'trail_shared.dart';
import 'trail_watch_card.dart';

/// "Meu caminho": os jogos do atleta num trilho só, do primeiro à final.
///
/// Cada estado tem marcador e texto próprios (visto + "Vitória", xis +
/// "Derrota", anel + selo, contorno cheio + "Depois", tracejado + "Se
/// vencer"); a cor só reforça. O trilho é cheio no que é certo e tracejado no
/// que depende de resultado.
///
/// O destino de derrota não é uma parada do trilho: sai dele num ramo para a
/// direita, enquanto a linha principal segue direto até o "Se vencer".
class TrailTimeline extends StatelessWidget {
  const TrailTimeline({
    super.key,
    required this.data,
    required this.onOpenMatch,
    required this.onOpenFullBracket,
  });

  final TrailData data;
  final ValueChanged<String> onOpenMatch;
  final void Function({String? focusMatchId}) onOpenFullBracket;

  @override
  Widget build(BuildContext context) {
    final steps = data.trail.steps;
    final watch = data.trail.watchStep;
    // Só o primeiro passo do caminho de vitória diz "Se vencer": os seguintes
    // dependem dele, e repetir a condição em toda linha vira ruído.
    final firstWin = steps
        .where(
          (s) =>
              s.kind == BracketTrailStepKind.projected &&
              !s.viaLoss &&
              !s.isConfirmed,
        )
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, step) in steps.indexed)
          _StepRow(
            data: data,
            step: step,
            previous: steps.take(i).where((s) => !_isBranch(s)).lastOrNull,
            next: steps.skip(i + 1).where((s) => !_isBranch(s)).firstOrNull,
            branchNext: i + 1 < steps.length && _isBranch(steps[i + 1]),
            last: i == steps.length - 1,
            ifWin: identical(step, firstWin),
            watched: identical(step, watch),
            onOpenMatch: onOpenMatch,
            onOpenFullBracket: onOpenFullBracket,
          ),
      ],
    );
  }
}

bool _isBranch(BracketTrailStep step) =>
    step.kind == BracketTrailStepKind.projected && step.viaLoss;

const double _gutter = 28;
const double _gutterGap = 12;
const double _rowGap = 18;

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.data,
    required this.step,
    required this.previous,
    required this.next,
    required this.branchNext,
    required this.last,
    required this.ifWin,
    required this.watched,
    required this.onOpenMatch,
    required this.onOpenFullBracket,
  });

  final TrailData data;
  final BracketTrailStep step;

  /// Vizinhos no trilho PRINCIPAL (o ramo de derrota não conta).
  final BracketTrailStep? previous;
  final BracketTrailStep? next;

  /// A linha seguinte é o ramo de derrota.
  final bool branchNext;
  final bool last;
  final bool ifWin;
  final bool watched;
  final ValueChanged<String> onOpenMatch;
  final void Function({String? focusMatchId}) onOpenFullBracket;

  bool get _opensBracket =>
      step.kind == BracketTrailStepKind.projected && !step.isConfirmed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final match = step.match;
    final branch = _isBranch(step);
    final stage = _stageOf(step);
    final current = step.kind == BracketTrailStepKind.current;
    final isFinal = stage == TournamentMatchRowStage.grandFinal;
    final isThird = stage == TournamentMatchRowStage.thirdPlace;
    final opponent = data.opponentOf(step);
    final feeder = watched ? step.opponentFeeder : null;

    // A final é o destino: maior e em ouro, como no topo de um pódio.
    final bigFinal = isFinal && !branch && step.won != false;
    final phaseColor = current
        ? colors.trailAccent
        : bigFinal
            ? colors.trailGold
            : isThird
                ? colors.trailBronze
                : colors.onSurface;

    final (trailing, spokenResult) = _trailing(context);
    final (condition, detail) = _detail(opponent, feeder != null);
    final partials = step.kind == BracketTrailStepKind.played
        ? trailPartialsOf(match, sideA: data.athleteIsSideA(match) ?? true)
        : '';
    final when = current ? trailWhenWhere(match, data.now) : '';

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrailPressable(
          scale: 1,
          onTap: () => _opensBracket
              ? onOpenFullBracket(focusMatchId: match.id)
              : onOpenMatch(match.id),
          semanticLabel: [
            step.phaseLabel,
            spokenResult,
            '$condition$detail',
            if (when.isNotEmpty) when,
            if (partials.isNotEmpty) partials,
            if (_opensBracket) 'Ver na chave completa',
          ].join(', '),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _gutter,
                  height: _gutter,
                  child: Center(child: _Marker(step: step, stage: stage)),
                ),
                const SizedBox(width: _gutterGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: _gutter),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          heightFactor: 1,
                          child: SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10,
                              children: [
                                Text(
                                  trailPhaseShort(step.phaseLabel),
                                  style: AppTypography.soraRegular(
                                    fontSize: bigFinal ? 22 : 15,
                                    fontWeight: current || bigFinal
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                    letterSpacing: bigFinal ? -0.4 : -0.1,
                                    height: bigFinal ? 28 / 22 : 24 / 15,
                                    color: phaseColor,
                                  ),
                                ),
                                trailing,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          children: [
                            if (condition.isNotEmpty)
                              TextSpan(
                                text: condition,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurface,
                                ),
                              ),
                            TextSpan(text: detail),
                          ],
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.soraRegular(
                          fontSize: 13,
                          fontWeight:
                              current ? FontWeight.w600 : FontWeight.w400,
                          height: 20 / 13,
                          color: current ? colors.onSurface : colors.trailSoft,
                        ),
                      ),
                      // Linha própria: um nome de equipe longo não pode
                      // empurrar a hora para fora.
                      if (when.isNotEmpty)
                        Text(
                          when,
                          style: AppTypography.soraRegular(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            height: 20 / 13,
                            color: colors.trailSoft,
                          ),
                        ),
                      if (partials.isNotEmpty)
                        Text(
                          partials,
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            height: 18 / 12,
                            color: colors.trailSoft,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (feeder != null)
          Padding(
            padding: const EdgeInsets.only(
              left: _gutter + _gutterGap,
              top: 8,
              bottom: 4,
            ),
            child: TrailWatchCard(
              data: data,
              feeder: feeder,
              onOpenMatch: onOpenMatch,
            ),
          ),
      ],
    );

    return CustomPaint(
      painter: _railPainter(colors, branch: branch, isFinal: isFinal),
      child: Padding(
        padding: EdgeInsets.only(
          left: branch ? _gutter : 0,
          bottom: last ? 0 : _rowGap,
        ),
        child: content,
      ),
    );
  }

  _RailPainter? _railPainter(
    AppThemeColors colors, {
    required bool branch,
    required bool isFinal,
  }) {
    final target = next;
    // No ramo, a linha que passa direto é a de quem veio antes dele.
    final source = branch ? previous : step;
    if (!branch && target == null && !branchNext) return null;
    return _RailPainter(
      from: source == null ? colors.trailPending : _tone(colors, source),
      to: target == null ? null : _tone(colors, target),
      dashed: target != null && _isConditional(target),
      startAt: branch ? 0 : _markerRadius(step, isFinal),
      nextRadius: target == null
          ? 0
          : _markerRadius(
              target,
              _stageOf(target) == TournamentMatchRowStage.grandFinal,
            ),
      passesThrough: branchNext,
      // Mesma cor da linha principal: os dois caminhos saem do jogo atual.
      branch: !branch
          ? null
          : source == null
              ? colors.trailPending
              : _tone(colors, source),
      stubOnly: target == null,
    );
  }

  TournamentMatchRowStage? _stageOf(BracketTrailStep step) {
    final stage = data.rowOf(step.match).stage;
    // Final gravada com o tipo genérico `knockout`: o domínio já a rotula.
    return stage ??
        (step.phaseLabel == 'Final'
            ? TournamentMatchRowStage.grandFinal
            : null);
  }

  /// O canto direito do passo e como ele é lido em voz alta.
  (Widget, String) _trailing(BuildContext context) {
    final colors = context.themeColors;
    final match = step.match;
    switch (step.kind) {
      case BracketTrailStepKind.played:
        final won = step.won;
        final word = match.isCanceled
            ? 'Cancelada'
            : won == null
                ? 'Sem resultado'
                : won
                    ? 'Vitória'
                    : 'Derrota';
        final color = won == null
            ? colors.onSurfaceMuted
            : won
                ? colors.win
                : colors.live;
        final score = won == null ? '' : trailScoreOf(match, data.trail.teamId);
        return (
          Text.rich(
            TextSpan(
              text: score.isEmpty ? word : '$word  ',
              children: [
                if (score.isNotEmpty)
                  TextSpan(
                    text: score,
                    style: AppTypography.mono(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 24 / 14,
              color: color,
            ),
          ),
          '$word $score'.trim(),
        );
      case BracketTrailStepKind.current:
        final label = match.isInProgress
            ? 'Ao vivo'
            : match.isOnCourt
                ? 'Sua vez'
                : TrailClock.of(match, data.now).kind == TrailClockKind.now
                    ? 'Agora'
                    : 'Próximo';
        return (
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: match.isInProgress ? AppColors.live : AppColors.brand,
              borderRadius: AppRadii.pillAll,
            ),
            child: Text(
              label,
              style: AppTypography.soraRegular(
                fontSize: 12,
                height: 16 / 12,
                color: AppColors.black,
              ),
            ),
          ),
          label,
        );
      case BracketTrailStepKind.projected:
        final label = trailWhenWhere(match, data.now);
        return (
          Text(
            label,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: step.isConfirmed ? FontWeight.w600 : FontWeight.w500,
              height: 24 / 14,
              color: step.isConfirmed ? colors.onSurface : colors.trailSoft,
            ),
          ),
          label,
        );
    }
  }

  /// A condição do passo ("Se vencer, ") e o resto da frase.
  (String, String) _detail(TrailSide opponent, bool hasWatchCard) {
    final unknown =
        !opponent.defined && opponent.name == 'Adversário a definir';
    final against =
        unknown ? opponent.inSentence : 'contra ${opponent.inSentence}';
    if (step.kind == BracketTrailStepKind.played) return ('', against);

    final condition = step.kind == BracketTrailStepKind.current
        ? ''
        : step.isConfirmed
            ? 'Depois, '
            : step.viaLoss
                ? 'Se perder, '
                : ifWin
                    ? 'Se vencer, '
                    : '';
    final rest = hasWatchCard ? 'seu adversário sai daqui' : against;
    return condition.isEmpty && (hasWatchCard || !opponent.defined)
        ? ('', '${rest[0].toUpperCase()}${rest.substring(1)}')
        : (condition, rest);
  }

  static bool _isConditional(BracketTrailStep step) =>
      step.kind == BracketTrailStepKind.projected && !step.isConfirmed;

  static double _markerRadius(BracketTrailStep step, bool isFinal) =>
      step.kind == BracketTrailStepKind.current ||
              (isFinal && step.won != false)
          ? 14
          : step.kind == BracketTrailStepKind.played
              ? 12
              : 11;

  static Color _tone(AppThemeColors colors, BracketTrailStep step) =>
      switch (step.kind) {
        BracketTrailStepKind.current => AppColors.brand,
        BracketTrailStepKind.projected => colors.trailPending,
        BracketTrailStepKind.played => switch (step.won) {
            true => AppColors.win,
            false => AppColors.live,
            null => colors.trailPending,
          },
      };
}

class _Marker extends StatelessWidget {
  const _Marker({required this.step, required this.stage});

  final BracketTrailStep step;
  final TournamentMatchRowStage? stage;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;

    if (step.kind == BracketTrailStepKind.current) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.white,
          border: Border.all(color: AppColors.brand, width: 7),
        ),
      );
    }
    if (_isBranch(step)) {
      final tone = stage == TournamentMatchRowStage.thirdPlace
          ? colors.trailBronze
          : colors.trailSoft;
      return _outlined(
        tone,
        Icon(Icons.south_east_rounded, size: 12, color: tone),
      );
    }
    if (stage == TournamentMatchRowStage.grandFinal && step.won != false) {
      return _filled(28, kMatchCardGold, Icons.emoji_events_rounded, 17);
    }
    if (step.kind == BracketTrailStepKind.projected) {
      // Contorno cheio = jogo marcado; tracejado = só se chegar lá.
      if (step.isConfirmed) {
        return Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colors.trailSoft, width: 2.5),
          ),
        );
      }
      return _outlined(colors.trailPending, null);
    }
    return switch (step.won) {
      true => _filled(24, AppColors.win, Icons.check_rounded, 17),
      false => _filled(24, AppColors.live, Icons.close_rounded, 16),
      null => _filled(24, colors.onSurfaceMuted, Icons.remove_rounded, 16),
    };
  }

  Widget _outlined(Color color, Widget? child) => CustomPaint(
        painter: TrailDashedCirclePainter(color: color, stroke: 2.5),
        child: SizedBox.square(dimension: 22, child: child),
      );

  Widget _filled(double size, Color color, IconData icon, double iconSize) =>
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, size: iconSize, color: AppColors.black),
      );
}

/// O trilho entre um marcador e o seguinte. Desenha até ENCOSTAR no próximo,
/// passando da própria altura: é o que mantém a linha contínua entre linhas de
/// alturas diferentes.
class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.from,
    required this.to,
    required this.dashed,
    required this.startAt,
    required this.nextRadius,
    required this.passesThrough,
    required this.branch,
    required this.stubOnly,
  });

  final Color from;
  final Color? to;
  final bool dashed;
  final double startAt;
  final double nextRadius;

  /// A linha de baixo é um ramo: o trilho não para nela, cruza.
  final bool passesThrough;

  /// Cor do cotovelo até o marcador recuado; `null` fora do ramo.
  final Color? branch;

  /// Não há parada seguinte no trilho principal: só alimenta o ramo.
  final bool stubOnly;

  static const _x = _gutter / 2;
  static const _mid = _gutter / 2;

  /// Onde o ramo se solta do trilho, medido a partir do centro do marcador.
  static const double _elbow = 13;

  @override
  void paint(Canvas canvas, Size size) {
    final arm = branch;
    if (arm != null) {
      final path = Path()
        ..moveTo(_x, _mid - _elbow)
        ..quadraticBezierTo(_x, _mid, _x + _elbow, _mid)
        ..lineTo(_gutter + 1, _mid);
      canvas.drawPath(
        path,
        Paint()
          ..color = arm
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      if (stubOnly) return;
    }

    final gap = dashed && startAt > 0 ? 4 : 0;
    final top = arm != null ? _mid : _mid + startAt + gap;
    final bottom = passesThrough
        ? size.height + (stubOnly ? _mid - _elbow : _mid)
        : size.height + _mid - nextRadius - (dashed ? 3 : 0);
    if (bottom <= top) return;

    final paint = Paint()..strokeWidth = 3;
    final conditional = dashed || stubOnly;
    if (!conditional) {
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [from, to ?? from],
      ).createShader(Rect.fromLTRB(_x - 2, top, _x + 2, bottom));
      canvas.drawLine(Offset(_x, top - 1), Offset(_x, bottom + 1), paint);
      return;
    }
    paint.color = from;
    for (var y = top; y < bottom; y += 8) {
      canvas.drawLine(
        Offset(_x, y),
        Offset(_x, math.min(y + 5, bottom)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.from != from ||
      old.to != to ||
      old.dashed != dashed ||
      old.startAt != startAt ||
      old.nextRadius != nextRadius ||
      old.passesThrough != passesThrough ||
      old.branch != branch ||
      old.stubOnly != stubOnly;
}
