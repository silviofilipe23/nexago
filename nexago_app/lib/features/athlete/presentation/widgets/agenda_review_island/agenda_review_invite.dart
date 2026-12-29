import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_review_island_logic.dart';
import '../../../domain/arena_review.dart';
import '../../../domain/arena_review_eligibility.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import '../arena_review_pulso/pulso_glass.dart';
import '../arena_review_pulso/pulso_look.dart';
import 'agenda_review_art.dart';
import 'agenda_review_fitted_text.dart';
import 'agenda_review_look.dart';
import 'agenda_review_stars.dart';
import 'agenda_review_swipe.dart';

/// A ilha à espera da nota: a foto da arena com o carimbo da reserva, a
/// pergunta, as cinco estrelas e o "Agora não".
class AgendaReviewInvite extends StatefulWidget {
  const AgendaReviewInvite({
    super.key,
    required this.review,
    required this.coverLoading,
    required this.rating,
    required this.metrics,
    required this.now,
    required this.wink,
    required this.allowSwipeUp,
    required this.onRate,
    required this.onDismiss,
  });

  final PendingArenaReview review;

  /// A capa ainda está sendo procurada no cadastro da arena.
  final bool coverLoading;

  /// Nota já fixada: a tela de avaliar está abrindo ou aberta.
  final int? rating;
  final AgendaReviewIslandMetrics metrics;
  final DateTime now;
  final bool wink;
  final bool allowSwipeUp;
  final ValueChanged<int> onRate;
  final VoidCallback onDismiss;

  @override
  State<AgendaReviewInvite> createState() => _AgendaReviewInviteState();
}

class _AgendaReviewInviteState extends State<AgendaReviewInvite> {
  static const double _touchScale = 1.025;
  static const double _closeSize = 44;
  static const double _closeRight = 2;
  static const Color _closeInk = Color(0xFFC6C6CE);

  /// Estrela sob o dedo.
  int? _preview;

  AgendaReviewIslandMetrics get _m => widget.metrics;
  bool get _rated => widget.rating != null;
  int? get _shown => widget.rating ?? _preview;

  void _settle(int rating) {
    setState(() => _preview = null);
    widget.onRate(rating);
  }

  @override
  Widget build(BuildContext context) {
    final touching = _preview != null;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: agendaReviewSpoken(widget.review, now: widget.now),
      child: AnimatedScale(
        scale: touching ? _touchScale : 1,
        duration: PulsoMotion.of(context, PulsoMotion.light),
        curve: PulsoMotion.ease,
        child: AgendaReviewSwipe(
          enabled: !_rated && !touching,
          allowUp: widget.allowSwipeUp,
          onDismiss: widget.onDismiss,
          builder: _capsule,
        ),
      ),
    );
  }

  Widget _capsule(BuildContext context, Widget zone) {
    final shown = _shown;
    return AgendaReviewCapsule(
      light: shown == null
          ? AgendaReviewLook.warmLight
          : PulsoLook.mood(arenaPulsoMoodOf(shown)),
      child: SizedBox(
        width: _m.width,
        height: _m.height,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: AgendaReviewIslandMetrics.photoWidth,
              child: ExcludeSemantics(child: _photo(shown)),
            ),
            Positioned.fill(
              child: ExcludeSemantics(child: IgnorePointer(child: _texts())),
            ),
            Positioned.fill(child: zone),
            _close(shown),
            _stars(shown),
          ],
        ),
      ),
    );
  }

  /// Some com o dedo nas estrelas, sem sair da árvore: tirá-lo daqui recriaria
  /// as estrelas no meio do gesto.
  Widget _close(int? shown) => Positioned(
    right: _closeRight,
    top: 0,
    width: _closeSize,
    height: _closeSize,
    child: Visibility.maintain(
      visible: shown == null,
      child: PulsoPressable(
        key: const ValueKey('agenda-review-dismiss'),
        label: 'Agora não',
        onTap: shown == null ? widget.onDismiss : null,
        child: const Center(
          child: Icon(Icons.close_rounded, size: 20, color: _closeInk),
        ),
      ),
    ),
  );

  Widget _stars(int? shown) => Positioned(
    left: AgendaReviewIslandMetrics.starsLeft,
    bottom: 0,
    child: AgendaReviewStars(
      metrics: _m,
      rating: shown,
      touching: _preview != null,
      enabled: !_rated,
      wink: widget.wink,
      onPreview: (star) => setState(() => _preview = star),
      onSettle: _settle,
    ),
  );

  /// A foto some para a direita e escurece embaixo, onde está o carimbo.
  Widget _photo(int? shown) => AgendaReviewPhotoFade(
    child: Stack(
      fit: StackFit.expand,
      children: [
        AgendaReviewArt(
          coverUrl: widget.review.coverUrl,
          loading: widget.coverLoading,
          sport: widget.review.sport,
          rating: shown,
          // Sem a coluna do XP, ele ocupa o canto do ícone.
          iconAlignment: _m.xpBesideStars
              ? const Alignment(0, -0.83)
              : const Alignment(0.45, -0.83),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [PulsoLook.shade(0), PulsoLook.shade(0.62)],
              stops: const [0.26, 0.62],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _texts() {
    final shown = _shown;
    final top = _m.belowPendencies ? 7.0 : 9.0;
    return Stack(
      children: [
        Positioned(
          left: 14,
          bottom: 9,
          width: AgendaReviewIslandMetrics.photoWidth - 16,
          child: _Stamp(review: widget.review, now: widget.now),
        ),
        Positioned(
          left: AgendaReviewIslandMetrics.textLeft,
          right: shown == null ? _closeSize + _closeRight : 20,
          top: top,
          child: AnimatedSwitcher(
            duration: PulsoMotion.of(context, PulsoMotion.press),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topLeft,
              children: [...previous, ?current],
            ),
            child: shown == null
                ? _question()
                : _MoodLine(
                    key: ValueKey(shown),
                    rating: shown,
                    touching: _preview != null,
                  ),
          ),
        ),
        if (shown == null) _xp(top),
      ],
    );
  }

  Widget _question() => AgendaReviewFittedText(
    agendaReviewQuestion(widget.review.arenaName),
    key: const ValueKey('agenda-review-question'),
    maxLines: 2,
    lineHeight: 1.19,
    sizes: agendaReviewShortName(widget.review.arenaName)
        ? const [15, 13.5, 12.5, 11.5]
        : const [13.5, 12.5, 11.5],
    style: AppTypography.soraRegular(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.03,
      color: AppColors.white,
    ),
  );

  Widget _xp(double top) {
    final beside = _m.xpBesideStars;
    return Positioned(
      left: beside ? null : 14,
      top: beside ? null : top,
      right: beside ? 13.5 : null,
      bottom: beside ? (_m.belowPendencies ? 9 : 13) : null,
      child: Text(
        beside ? '+$arenaReviewXp\nXP' : '+$arenaReviewXp XP',
        textAlign: TextAlign.center,
        style: AppTypography.mono(
          fontSize: 11,
          height: 13 / 11,
          color: PulsoLook.brandText,
        ).copyWith(shadows: beside ? null : AgendaReviewLook.onPhoto),
      ),
    );
  }
}

/// "ONTEM / Quadra 2 / 18:00 – 19:00", sobre a foto.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.review, required this.now});

  final PendingArenaReview review;
  final DateTime now;

  static const double _size = 11;
  static const double _line = 14 / 11;

  @override
  Widget build(BuildContext context) {
    final day = agendaReviewDayLabel(review.dateRaw, now: now);
    final court = review.courtName.trim();
    final hours = agendaReviewHours(review);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (day.isNotEmpty) _mono(day, spacing: 0.22),
        if (court.isNotEmpty)
          AgendaReviewFittedText(
            court,
            maxLines: 1,
            lineHeight: _line,
            sizes: const [_size, _size - 1],
            style: AppTypography.soraRegular(
              fontWeight: FontWeight.w500,
              letterSpacing: -0.055,
              color: AppColors.white,
            ).copyWith(shadows: AgendaReviewLook.onPhoto),
          ),
        if (hours.isNotEmpty) _mono(hours, spacing: -0.66),
      ],
    );
  }

  Widget _mono(String text, {required double spacing}) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      style: AppTypography.mono(
        fontSize: _size,
        fontWeight: FontWeight.w600,
        height: _line,
        letterSpacing: spacing,
        color: AppColors.white,
      ).copyWith(shadows: AgendaReviewLook.onPhoto),
    ),
  );
}

/// A palavra da nota no lugar da pergunta; com o dedo ainda nas estrelas, o
/// que falta fazer.
class _MoodLine extends StatelessWidget {
  const _MoodLine({super.key, required this.rating, required this.touching});

  final int rating;
  final bool touching;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        arenaReviewMoodLabel(rating),
        maxLines: 1,
        style: AppTypography.soraRegular(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.1,
          height: 32 / 24,
          color: PulsoLook.mood(arenaPulsoMoodOf(rating)),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Opacity(
          opacity: touching ? 1 : 0,
          child: Align(
            alignment: Alignment.centerRight,
            heightFactor: 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Solte para avaliar',
                maxLines: 1,
                style: AppTypography.soraRegular(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: PulsoLook.textSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
