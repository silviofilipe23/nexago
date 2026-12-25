import 'package:flutter/material.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'find_professor_style.dart';

/// Doca da zona do polegar: modalidade + busca. Com a busca aberta, o campo
/// ocupa o lugar do controle.
class FindProfessorDock extends StatelessWidget {
  const FindProfessorDock({
    super.key,
    required this.modalities,
    required this.sport,
    required this.loading,
    required this.searching,
    required this.controller,
    required this.onSport,
    required this.onOpenSearch,
    required this.onCloseSearch,
    required this.onText,
    required this.onSubmit,
  });

  final List<String> modalities;

  /// Modalidade escolhida; vazia = todas.
  final String sport;

  /// Antes da primeira resposta as modalidades não são conhecidas.
  final bool loading;
  final bool searching;
  final TextEditingController controller;
  final ValueChanged<String> onSport;
  final VoidCallback onOpenSearch;
  final VoidCallback onCloseSearch;
  final ValueChanged<String> onText;
  final ValueChanged<String> onSubmit;

  static const double height = 54;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      height: height,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.base,
        child: searching ? _search(colors) : _browse(colors),
      ),
    );
  }

  Widget _browse(AppThemeColors colors) {
    final waiting = modalities.isEmpty && loading;
    final segmented = waiting || modalities.length > 1;
    return Row(
      key: const ValueKey('browse'),
      children: [
        Expanded(
          child: waiting
              ? DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.deckCard,
                    shape: const StadiumBorder(),
                  ),
                  child: const SizedBox(height: height),
                )
              : segmented
                  ? _SportSegment(
                      modalities: modalities,
                      sport: sport,
                      onSport: onSport,
                    )
                  : _SearchPill(onTap: onOpenSearch),
        ),
        if (segmented) ...[
          const SizedBox(width: 8),
          FindProfessorRoundButton(
            key: const Key('find-professor-search-open'),
            icon: Icons.search_rounded,
            label: 'Buscar professor',
            size: height,
            background: colors.deckCard,
            onPressed: onOpenSearch,
          ),
        ],
      ],
    );
  }

  Widget _search(AppThemeColors colors) {
    final style = AppTypography.soraRegular(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      color: colors.onSurface,
    );
    return Row(
      key: const ValueKey('search'),
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.isDark ? colors.surfaceSheet : colors.deckCard,
              shape: const StadiumBorder(),
            ),
            child: Center(
              child: TextField(
                key: const Key('find-professor-search'),
                controller: controller,
                autofocus: true,
                autocorrect: false,
                onChanged: onText,
                onSubmitted: onSubmit,
                textInputAction: TextInputAction.search,
                cursorColor: colors.brandText,
                style: style,
                decoration: InputDecoration(
                  isCollapsed: true,
                  hintText: 'Nome, arena ou cidade',
                  hintMaxLines: 1,
                  hintStyle: style.copyWith(color: colors.onSurfaceMuted),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 18, right: 10),
                    child: Icon(
                      Icons.search_rounded,
                      size: 22,
                      color: colors.onSurface,
                    ),
                  ),
                  prefixIconConstraints:
                      const BoxConstraints(minHeight: height),
                  contentPadding: const EdgeInsets.fromLTRB(0, 14, 18, 14),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        FindProfessorRoundButton(
          key: const Key('find-professor-search-close'),
          icon: Icons.close_rounded,
          label: 'Fechar busca',
          size: height,
          background: colors.deckCard,
          onPressed: onCloseSearch,
        ),
      ],
    );
  }
}

/// Sem modalidades para escolher, a doca inteira abre a busca.
class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      label: 'Buscar professor',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.deckCard,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('find-professor-search-open'),
          onTap: onTap,
          child: Container(
            height: FindProfessorDock.height,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 22, color: colors.onSurface),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Nome, arena ou cidade',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                      color: colors.onSurfaceMuted,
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
}

/// "Todas" + modalidades. Até três dividem a largura; com mais, rola.
class _SportSegment extends StatefulWidget {
  const _SportSegment({
    required this.modalities,
    required this.sport,
    required this.onSport,
  });

  final List<String> modalities;
  final String sport;
  final ValueChanged<String> onSport;

  @override
  State<_SportSegment> createState() => _SportSegmentState();
}

class _SportSegmentState extends State<_SportSegment> {
  static const double _pad = 4;
  static const double _scrollItem = 80;

  /// Menos que isto por opção, o rótulo encolheria: rola.
  static const double _minFixedItem = 64;
  static const int _maxFixed = 3;

  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(int i, double itemWidth) {
    widget.onSport(i == 0 ? '' : widget.modalities[i - 1]);
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final target = (itemWidth * (i + 0.5) - position.viewportDimension / 2)
        .clamp(0.0, position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(target,
          duration: AppMotion.slow, curve: AppMotion.curve);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final options = ['', ...widget.modalities];
    final selected = options.indexOf(widget.sport).clamp(0, options.length - 1);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: colors.deckCard,
        shape: const StadiumBorder(),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
          final share = (box.maxWidth - 2 * _pad) / options.length;
          final scrolls = widget.modalities.length > _maxFixed ||
              share < _minFixedItem * textScale;
          final itemWidth = scrolls ? _scrollItem * textScale : share;
          final track = SizedBox(
            width: itemWidth * options.length,
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 320),
                  curve: AppMotion.curve,
                  left: itemWidth * selected,
                  top: 0,
                  bottom: 0,
                  width: itemWidth,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colors.onSurface.withValues(alpha: 0.14),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final (i, option) in options.indexed)
                      _option(colors, option, i, i == selected, itemWidth),
                  ],
                ),
              ],
            ),
          );
          return SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: scrolls ? null : const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(_pad),
            child: track,
          );
        },
      ),
    );
  }

  Widget _option(
    AppThemeColors colors,
    String option,
    int i,
    bool selected,
    double width,
  ) {
    final label = option.isEmpty ? 'Todas' : option;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: () => _select(i, width),
      child: GestureDetector(
        key: Key(option.isEmpty
            ? 'find-professor-sport-all'
            : 'find-professor-sport-$option'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _select(i, width),
        child: SizedBox(
          width: width,
          height: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                findProfessorTwoLines(label).join('\n'),
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  letterSpacing: 0,
                  height: 15 / 12,
                  color: selected ? colors.onSurface : colors.onSurfaceMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
