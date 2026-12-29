import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_notifications_logic.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import 'triage_deck_copy.dart';
import 'triage_deck_geometry.dart';
import 'triage_deck_palette.dart';

const double _actionsHeight = 52;
const double _textInset = 20;
const double _actionsInset = 16;
const double _textGap = 8;

/// Folga entre o texto e os botões.
const double _actionsGap = 14;

/// Altura do texto no protótipo; mensagem curta fica centrada nela.
const double _minTextHeight = 114;
const int _maxHeadlineLines = 2;
const int _maxBodyLines = 5;

TextStyle _headlineStyle(TriageDeckCopy copy) => copy.isCountdown
    ? AppTypography.soraRegular(fontSize: 48, letterSpacing: -1.6, height: 1.05)
    : AppTypography.soraRegular(
        fontSize: 25,
        letterSpacing: -0.5,
        height: 1.15,
      );

TextStyle _bodyStyle() => AppTypography.ui(fontSize: 16, height: 1.36);

/// A altura dos cartões do baralho: a do que tem mais texto, igual para todos,
/// para as abas ficarem alinhadas e nada pular ao trocar a frente.
double triageDeckCardHeight(
  BuildContext context,
  List<TriageCard> cards,
  double width,
) {
  final textWidth = width - _textInset * 2;
  double heightOf(String text, TextStyle style, int maxLines) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: maxLines,
    )..layout(maxWidth: textWidth);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  final tallest = cards.fold(_minTextHeight, (tallest, card) {
    final copy = TriageDeckCopy.of(card);
    final headline = heightOf(
      copy.headline,
      _headlineStyle(copy),
      copy.isCountdown ? 1 : _maxHeadlineLines,
    );
    final body = copy.body.isEmpty
        ? 0.0
        : _textGap + heightOf(copy.body, _bodyStyle(), _maxBodyLines);
    return math.max(tallest, headline + body);
  });
  return (kTriageDeckHeaderHeight +
          _bodyTop +
          tallest +
          _actionsGap +
          _actionsHeight +
          _actionsInset)
      .ceilToDouble();
}

const double _bodyTop = 4;

/// O miolo do cartão: texto e, embaixo, as ações ou o desfecho.
class TriageDeckCardBody extends StatelessWidget {
  const TriageDeckCardBody({
    super.key,
    required this.card,
    required this.onPrimary,
    required this.onSecondary,
    required this.onOpen,
  });

  final TriageCard card;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;
  final VoidCallback onOpen;

  bool get _isSettling => card.decline != null;

  @override
  Widget build(BuildContext context) {
    final palette = triageDeckPaletteOf(context, card);
    final canOpen = card.item.hasDestination && !_isSettling;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Semantics(
            container: true,
            button: canOpen,
            child: InkWell(
              onTap: canOpen ? onOpen : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  _textInset,
                  _bodyTop,
                  _textInset,
                  _actionsGap,
                ),
                child: _Message(
                  copy: TriageDeckCopy.of(card),
                  palette: palette,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            _actionsInset,
            0,
            _actionsInset,
            _actionsInset,
          ),
          child: SizedBox(
            height: _actionsHeight,
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.base,
              child: _footer(palette),
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer(TriageDeckPalette palette) {
    final outcome = card.outcome;
    if (outcome != null) return _Outcome(text: outcome, palette: palette);
    return _Actions(
      card: card,
      palette: palette,
      onPrimary: onPrimary,
      onSecondary: onSecondary,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.copy, required this.palette});

  final TriageDeckCopy copy;
  final TriageDeckPalette palette;

  @override
  Widget build(BuildContext context) {
    final headline = Text(
      copy.headline,
      maxLines: copy.isCountdown ? 1 : _maxHeadlineLines,
      overflow: TextOverflow.ellipsis,
      style: _headlineStyle(copy).copyWith(
        color: palette.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (copy.isCountdown)
          FittedBox(fit: BoxFit.scaleDown, child: headline)
        else
          headline,
        if (copy.body.isNotEmpty) ...[
          const SizedBox(height: _textGap),
          Text(
            copy.body,
            maxLines: _maxBodyLines,
            overflow: TextOverflow.ellipsis,
            style: _bodyStyle().copyWith(color: palette.muted),
          ),
        ],
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.card,
    required this.palette,
    required this.onPrimary,
    required this.onSecondary,
  });

  final TriageCard card;
  final TriageDeckPalette palette;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;

  @override
  Widget build(BuildContext context) {
    final primary = card.item.primaryAction;
    final secondary = card.item.secondaryAction;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (primary != null)
          Expanded(
            child: _ActionButton(
              key: const Key('triage-deck-primary'),
              action: primary,
              fill: palette.primaryFill,
              ink: palette.primaryInk,
              isDimmed: card.isDeclining,
              onTap: card.isDeclining ? null : onPrimary,
            ),
          ),
        if (secondary != null)
          Expanded(
            child: _ActionButton(
              key: const Key('triage-deck-secondary'),
              action: secondary,
              fill: palette.secondaryFill,
              ink: palette.ink,
              isWaiting: card.isDeclining,
              onTap: card.isDeclining ? null : onSecondary,
            ),
          ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.action,
    required this.fill,
    required this.ink,
    required this.onTap,
    this.isWaiting = false,
    this.isDimmed = false,
  });

  final AthleteNotificationAction action;
  final Color fill;
  final Color ink;
  final VoidCallback? onTap;
  final bool isWaiting;
  final bool isDimmed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: isWaiting ? '${action.label}, enviando' : action.label,
    excludeSemantics: true,
    onTap: onTap,
    child: Opacity(
      opacity: isDimmed ? 0.45 : 1,
      child: Material(
        color: fill,
        borderRadius: AppRadii.lgAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(child: isWaiting ? _progress() : _label()),
        ),
      ),
    ),
  );

  Widget _progress() => SizedBox.square(
    dimension: 20,
    child: CircularProgressIndicator(strokeWidth: 2.4, color: ink),
  );

  Widget _label() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        action.label,
        maxLines: 1,
        style: AppTypography.ui(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
    ),
  );
}

class _Outcome extends StatelessWidget {
  const _Outcome({required this.text, required this.palette});

  final String text;
  final TriageDeckPalette palette;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    container: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _textInset - _actionsInset,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.ui(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.ink,
          ),
        ),
      ),
    ),
  );
}
