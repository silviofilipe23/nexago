import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_review_island_logic.dart';
import '../../../domain/arena_review_eligibility.dart';
import '../arena_review_pulso/pulso_glass.dart';
import '../arena_review_pulso/pulso_glyph.dart';
import '../arena_review_pulso/pulso_look.dart';
import 'agenda_review_look.dart';

/// "Convite dispensado", com o Desfazer que se esvazia enquanto ainda vale.
class AgendaReviewDismissedNotice extends StatelessWidget {
  const AgendaReviewDismissedNotice({
    super.key,
    required this.metrics,
    required this.window,
    required this.onUndo,
  });

  final AgendaReviewIslandMetrics metrics;

  /// Quanto tempo o Desfazer dura.
  final Duration window;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) => _Arrival(
    child: AgendaReviewCapsule(
      color: AgendaReviewLook.noticeGround,
      radius: AgendaReviewLook.noticeRadius,
      child: SizedBox(
        width: metrics.width,
        height: metrics.dismissedHeight,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 4),
          child: Row(
            children: [
              Expanded(child: _text()),
              const SizedBox(width: 8),
              _UndoButton(window: window, onUndo: onUndo),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _text() => MergeSemantics(
    child: Semantics(
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Convite dispensado',
              style: AppTypography.soraRegular(
                fontSize: 13.5,
                letterSpacing: -0.35,
                height: 18 / 13.5,
                color: AppColors.white,
              ),
            ),
          ),
          Text(
            'Dá para avaliar no detalhe da reserva',
            maxLines: metrics.wrapsHint ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.15,
              height: 15 / 11,
              color: PulsoLook.textMuted,
            ),
          ),
        ],
      ),
    ),
  );
}

class _UndoButton extends StatelessWidget {
  const _UndoButton({required this.window, required this.onUndo});

  final Duration window;
  final VoidCallback onUndo;

  static const Size _size = Size(100, 44);

  @override
  Widget build(BuildContext context) => PulsoPressable(
    key: const ValueKey('agenda-review-undo'),
    onTap: onUndo,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(_size.height / 2),
      child: ColoredBox(
        color: PulsoLook.white(0.07),
        child: SizedBox.fromSize(
          size: _size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Com "reduzir movimento" o fundo fica cheio, parado.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 1, end: PulsoMotion.still(context) ? 1 : 0),
                duration: window,
                builder: (_, left, _) => FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: left,
                  child: ColoredBox(color: PulsoLook.white(0.1)),
                ),
              ),
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Desfazer',
                    style: AppTypography.soraRegular(
                      fontSize: 13.5,
                      letterSpacing: -0.35,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// "Avaliação enviada · +10 XP", numa linha só.
class AgendaReviewSentNotice extends StatelessWidget {
  const AgendaReviewSentNotice({super.key, required this.metrics});

  final AgendaReviewIslandMetrics metrics;

  static const double _width = 278;
  static const double _disc = 36;
  static const Color _check = Color(0xFF06140C);

  @override
  Widget build(BuildContext context) => _Arrival(
    child: Semantics(
      container: true,
      liveRegion: true,
      label: 'Avaliação enviada. Mais $arenaReviewXp XP',
      excludeSemantics: true,
      child: AgendaReviewCapsule(
        light: AppColors.win,
        radius: AgendaReviewLook.noticeRadius,
        child: SizedBox(
          width: _width.clamp(0, metrics.width).toDouble(),
          height: metrics.sentHeight,
          child: Padding(
            padding: const EdgeInsets.only(left: 8, right: 18),
            child: Row(
              children: [
                const _Pop(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.win,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(
                      dimension: _disc,
                      child: Center(
                        child: PulsoIcon(
                          PulsoGlyph.check,
                          color: _check,
                          size: 20,
                          stroke: 2.8,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(child: _line()),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _line() => FittedBox(
    fit: BoxFit.scaleDown,
    child: SizedBox(
      width: _width - 8 - _disc - 11 - 18,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Avaliação enviada',
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  letterSpacing: -0.4,
                  color: AppColors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '+$arenaReviewXp XP',
            style: AppTypography.mono(fontSize: 13, color: PulsoLook.brandText),
          ),
        ],
      ),
    ),
  );
}

/// A cápsula menor nasce do tamanho da ilha que saiu.
class _Arrival extends StatelessWidget {
  const _Arrival({required this.child});

  final Widget child;

  static const double _from = 0.86;

  @override
  Widget build(BuildContext context) =>
      _Spring(from: _from, duration: PulsoMotion.rise, child: child);
}

class _Pop extends StatelessWidget {
  const _Pop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _Spring(from: 0.4, duration: PulsoMotion.stage, child: child);
}

class _Spring extends StatelessWidget {
  const _Spring({
    required this.from,
    required this.duration,
    required this.child,
  });

  final double from;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: PulsoMotion.still(context) ? 1 : from, end: 1),
    duration: PulsoMotion.of(context, duration),
    curve: PulsoMotion.spring,
    child: child,
    builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
  );
}
