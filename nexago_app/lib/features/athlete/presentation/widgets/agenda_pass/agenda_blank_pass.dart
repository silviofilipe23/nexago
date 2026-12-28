import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../arenas/domain/arena_search_providers.dart';
import '../../../../friendly_match/domain/friendly_match_providers.dart';
import 'agenda_blank_pass_copy.dart';
import 'agenda_pass_card_deck.dart';
import 'agenda_pass_card_face.dart';
import 'agenda_pass_palette.dart';

/// Conta nova: para onde leva cada passe em branco.
enum AgendaBlankPassKind { rentals, tournaments, classes, friendly }

/// Os passes em branco (tracejados), as abas de texto e o botão laranja do
/// passe da frente. Ocupa a altura que o pai der.
class AgendaBlankPassCarousel extends ConsumerStatefulWidget {
  const AgendaBlankPassCarousel({super.key, required this.onAction});

  final ValueChanged<AgendaBlankPassKind> onAction;

  @override
  ConsumerState<AgendaBlankPassCarousel> createState() =>
      _AgendaBlankPassCarouselState();
}

class _AgendaBlankPassCarouselState
    extends ConsumerState<AgendaBlankPassCarousel> {
  static const _side = 16.0;

  final _controller = PageController();
  int _current = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(index);
      return;
    }
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final kinds = [
      for (final kind in AgendaBlankPassKind.values)
        if (kind != AgendaBlankPassKind.friendly || _friendlyMatchOpen) kind,
    ];
    final nearby = ref.watch(myBookingsNearbyTodayProvider).valueOrNull;
    final copies = [
      for (final kind in kinds)
        agendaBlankPassCopy(
          kind,
          freeArenas: nearby?.totalAvailableToday ?? 0,
          proximityPhrase: nearby?.proximityPhrase ?? '',
        ),
    ];
    final current = _current.clamp(0, kinds.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: AgendaPassDeckStage(
            controller: _controller,
            current: current,
            onPageChanged: (index) => setState(() => _current = index),
            onTapCard: (index) => widget.onAction(kinds[index]),
            cards: [
              for (final (index, copy) in copies.indexed)
                RepaintBoundary(
                  child: _BlankPass(
                    copy: copy,
                    onTap: () => widget.onAction(kinds[index]),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: AgendaPassTextScale(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BlankTabs(copies: copies, current: current, onSelect: _select),
                _BlankAction(
                  copy: copies[current],
                  onTap: () => widget.onAction(kinds[current]),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Bora Jogar desligado na configuração: não convida para o que não abre.
  bool get _friendlyMatchOpen =>
      ref.watch(friendlyMatchConfigProvider).valueOrNull?.enabled != false;
}

class _BlankPass extends StatelessWidget {
  const _BlankPass({required this.copy, required this.onTap});

  final AgendaBlankPassCopy copy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: '${copy.tab}. ${copy.face.title} ${copy.face.subtitle}',
    hint: copy.action,
    onTap: onTap,
    excludeSemantics: true,
    child: AgendaPassFace(
      data: copy.face,
      palette: agendaPassPalette(
        copy.color,
        style: AgendaPassStyle.blank,
        isDark: Theme.of(context).brightness == Brightness.dark,
      ),
    ),
  );
}

class _BlankTabs extends StatelessWidget {
  const _BlankTabs({
    required this.copies,
    required this.current,
    required this.onSelect,
  });

  final List<AgendaBlankPassCopy> copies;
  final int current;
  final ValueChanged<int> onSelect;

  /// "Bora Jogar" no tamanho desenhado. A fonte só cresce até onde a aba mais
  /// comprida cabe, para as quatro ficarem do mesmo tamanho.
  static const _longestTab = 72.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: LayoutBuilder(
      builder: (context, constraints) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: math.max(
          1,
          constraints.maxWidth / copies.length / _longestTab,
        ),
        child: Row(
          children: [
            for (final (index, copy) in copies.indexed)
              Expanded(child: _tab(context, copy, index)),
          ],
        ),
      ),
    ),
  );

  Widget _tab(BuildContext context, AgendaBlankPassCopy copy, int index) {
    final colors = context.themeColors;
    final selected = index == current;
    final underline = agendaPassPalette(
      copy.color,
      style: AgendaPassStyle.blank,
      isDark: colors.isDark,
    ).accent;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: copy.tab,
      onTap: () => onSelect(index),
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('agenda-blank-tab-$index'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  copy.tab,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    color: selected ? colors.onSurface : colors.onSurfaceMuted,
                    letterSpacing: -0.3,
                    height: 16 / 13,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 22,
              height: 4,
              decoration: BoxDecoration(
                color: selected ? underline : underline.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlankAction extends StatelessWidget {
  const _BlankAction({required this.copy, required this.onTap});

  final AgendaBlankPassCopy copy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: FilledButton(
      key: const Key('agenda-blank-action'),
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.black,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(copy.face.icon, size: 22, color: AppColors.black),
            const SizedBox(width: 9),
            Text(
              copy.action,
              style: AppTypography.soraRegular(
                fontSize: 17,
                color: AppColors.black,
                letterSpacing: -0.45,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
