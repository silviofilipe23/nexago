import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import 'triage_news_handlers.dart';
import 'triage_news_reveal.dart';
import 'triage_news_style.dart';
import 'triage_news_timeline.dart';

/// As novidades de um torneio num bloco só: recolhida mostra as duas mais
/// novas; aberta, todas em linha do tempo.
class TriageNewsPileBlock extends StatelessWidget {
  const TriageNewsPileBlock({
    super.key,
    required this.pile,
    required this.handlers,
  });

  static const Duration _duration = TriageNewsReveal.duration;

  /// Quanto as folhas de trás aparecem embaixo da pilha recolhida.
  static const double _stackDepth = 16;

  final TriageNewsPile pile;
  final TriageNewsHandlers handlers;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _duration;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kTriageNewsSideInset,
        6,
        kTriageNewsSideInset,
        12,
      ),
      child: Stack(
        children: [
          _sheetBehind(style.pileFurther, inset: 24, bottom: 0, duration),
          _sheetBehind(
            style.pileBehind,
            inset: 12,
            bottom: _stackDepth / 2,
            duration,
          ),
          AnimatedPadding(
            duration: duration,
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(bottom: pile.isOpen ? 0 : _stackDepth),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: style.pileShadow,
              ),
              child: Material(
                color: style.pile,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: _content(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheetBehind(
    Color color,
    Duration duration, {
    required double inset,
    required double bottom,
  }) => Positioned(
    left: inset,
    right: inset,
    bottom: bottom,
    height: 40,
    child: AnimatedOpacity(
      duration: duration,
      opacity: pile.isOpen ? 0 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(21),
        ),
      ),
    ),
  );

  Widget _content() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _toggle(),
      TriageNewsReveal(
        isVisible: pile.isOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TriageNewsTimeline(pile: pile, handlers: handlers),
            _PileActions(pile: pile, handlers: handlers),
          ],
        ),
      ),
    ],
  );

  /// Recolhida, o bloco inteiro abre; aberta, só o cabeçalho recolhe.
  Widget _toggle() {
    void onTap() => handlers.onTogglePile(pile.tournamentId);
    return Semantics(
      container: true,
      button: true,
      expanded: pile.isOpen,
      label: '${pile.title}, ${pile.total} notificações, $_unreadText',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PileHeader(pile: pile, unreadText: _unreadText),
            TriageNewsReveal(
              isVisible: !pile.isOpen,
              child: _PilePreview(pile: pile),
            ),
          ],
        ),
      ),
    );
  }

  String get _unreadText => pile.unreadCount == 0
      ? 'Todas lidas'
      : triageUnreadLabel(pile.unreadCount);
}

class _PileHeader extends StatelessWidget {
  const _PileHeader({required this.pile, required this.unreadText});

  final TriageNewsPile pile;
  final String unreadText;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    final colors = style.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.brand.withValues(
                alpha: colors.isDark ? 0.2 : 0.12,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.emoji_events_outlined,
              size: 22,
              color: colors.brandText,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: '${pile.title} ',
                    children: [
                      TextSpan(
                        text: '${pile.total}',
                        style: AppTypography.mono(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: colors.onSurfaceMuted,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 17,
                    color: colors.onSurface,
                    letterSpacing: -0.3,
                    height: 1.25,
                  ),
                ),
                Text(unreadText, style: style.caption),
              ],
            ),
          ),
          AnimatedRotation(
            turns: pile.isOpen ? 0.5 : 0,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : TriageNewsReveal.duration,
            curve: Curves.easeOutBack,
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _PilePreview extends StatelessWidget {
  const _PilePreview({required this.pile});

  final TriageNewsPile pile;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final item in pile.preview) _line(style, item),
          if (pile.rest.isNotEmpty)
            Text(
              'Mais ${pile.rest.length}',
              style: AppTypography.ui(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: style.colors.onSurface,
              ),
            ),
        ],
      ),
    );
  }

  Widget _line(TriageNewsStyle style, TriageItem item) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.title(isUnread: item.isUnread, fontSize: 14),
            ),
          ),
          Text(item.timeLabel, style: style.time),
        ],
      ),
      Text(
        triagePileBody(item.body, pile.title),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style.body(isUnread: false),
      ),
    ],
  );
}

class _PileActions extends StatelessWidget {
  const _PileActions({required this.pile, required this.handlers});

  final TriageNewsPile pile;
  final TriageNewsHandlers handlers;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    child: Row(
      spacing: 8,
      children: [
        if (pile.unreadCount > 0)
          Expanded(
            child: _PileButton(
              label: 'Marcar lidas',
              onTap: () => handlers.onMarkPileRead(pile.tournamentId),
            ),
          ),
        Expanded(
          child: _PileButton(
            label: 'Limpar pilha',
            onTap: () => handlers.onDismissPile(pile.tournamentId),
          ),
        ),
      ],
    ),
  );
}

class _PileButton extends StatelessWidget {
  const _PileButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    return Semantics(
      button: true,
      child: Material(
        color: style.pileButton,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppTypography.ui(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: style.colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
