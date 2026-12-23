import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_rank_colors.dart';
import 'season_rank_text.dart';

const double _minTouch = 44;
const double _sideInset = 20;
const _stateDuration = Duration(milliseconds: 200);

/// O alto da folha do ranking: alça, título, categorias, nota e seletor.
class SeasonRankHeader extends StatelessWidget {
  const SeasonRankHeader({
    super.key,
    required this.categories,
    required this.selected,
    required this.showsAthletes,
    required this.onCollapse,
    required this.onOpenRules,
    required this.onSelectCategory,
    required this.onSelectMode,
  });

  final List<LeagueSeasonCategory> categories;

  /// Nulo em liga sem categorias: ficam só a alça e o título.
  final LeagueSeasonCategory? selected;
  final bool showsAthletes;
  final VoidCallback onCollapse;
  final VoidCallback onOpenRules;
  final ValueChanged<String> onSelectCategory;

  /// Verdadeiro para "Atletas".
  final ValueChanged<bool> onSelectMode;

  @override
  Widget build(BuildContext context) {
    final selected = this.selected;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TitleBar(onCollapse: onCollapse, onOpenRules: onOpenRules),
        if (selected != null) ...[
          _CategoryRail(
            categories: categories,
            selectedId: selected.id,
            onSelect: onSelectCategory,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_sideInset, 8, _sideInset, 8),
            child: Row(
              children: [
                Expanded(
                  child: _ProgressNote(
                    text: selected.progressNote,
                    barsNote: selected.barsNote,
                  ),
                ),
                const SizedBox(width: 12),
                _ModeSwitch(
                  teamsLabel: selected.teamsLabel,
                  showsAthletes: showsAthletes,
                  onChanged: onSelectMode,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// A alça da folha (a mesma da faixa recolhida).
class SeasonRankHandle extends StatelessWidget {
  const SeasonRankHandle({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 4,
    decoration: BoxDecoration(
      color: context.themeColors.onSurface.withValues(alpha: 0.32),
      borderRadius: AppRadii.pillAll,
    ),
  );
}

class _TitleBar extends StatelessWidget {
  const _TitleBar({required this.onCollapse, required this.onOpenRules});

  static const double _handleTouchWidth = 96;
  static const double _titleTop = 24;

  final VoidCallback onCollapse;
  final VoidCallback onOpenRules;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(_sideInset, _titleTop, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Ranking',
                    style: seasonRankText(
                      22,
                      28,
                      FontWeight.w800,
                      colors.onSurface,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
              ),
              _RulesButton(onTap: onOpenRules),
            ],
          ),
        ),
        PosterPressable(
          onTap: onCollapse,
          semanticLabel: 'Baixar o ranking',
          child: const SizedBox(
            width: _handleTouchWidth,
            height: _minTouch,
            child: Padding(
              padding: EdgeInsets.only(top: 16),
              child: Align(
                alignment: Alignment.topCenter,
                child: SeasonRankHandle(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RulesButton extends StatelessWidget {
  const _RulesButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = posterSecondary(context);
    return PosterPressable(
      onTap: onTap,
      semanticLabel: 'Como pontua',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minTouch),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: ink),
              const SizedBox(width: 6),
              Text('Como pontua', style: _labelStyle(ink)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Trilho de categorias; a marcada fica no centro.
class _CategoryRail extends StatefulWidget {
  const _CategoryRail({
    required this.categories,
    required this.selectedId,
    required this.onSelect,
  });

  final List<LeagueSeasonCategory> categories;
  final String selectedId;
  final ValueChanged<String> onSelect;

  @override
  State<_CategoryRail> createState() => _CategoryRailState();
}

class _CategoryRailState extends State<_CategoryRail> {
  static const double _gap = 4;

  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _centerSelected(animated: false);
  }

  @override
  void didUpdateWidget(_CategoryRail old) {
    super.didUpdateWidget(old);
    if (old.selectedId != widget.selectedId) _centerSelected(animated: true);
  }

  void _centerSelected({required bool animated}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _selectedKey.currentContext;
      if (!mounted || chip == null) return;
      final jumps = !animated || MediaQuery.disableAnimationsOf(context);
      Scrollable.ensureVisible(
        chip,
        alignment: 0.5,
        duration: jumps ? Duration.zero : _stateDuration,
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(_sideInset, 4, _sideInset, 0),
    child: Row(
      children: [
        for (final (index, category) in widget.categories.indexed)
          Padding(
            padding: EdgeInsets.only(left: index == 0 ? 0 : _gap),
            child: KeyedSubtree(
              key: category.id == widget.selectedId ? _selectedKey : null,
              child: _CategoryChip(
                category: category,
                isSelected: category.id == widget.selectedId,
                onTap: () => widget.onSelect(category.id),
              ),
            ),
          ),
      ],
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.isSelected,
    required this.onTap,
  });

  final LeagueSeasonCategory category;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = isSelected ? colors.canvas : colors.onSurface;
    return PosterPressable(
      onTap: onTap,
      selected: isSelected,
      semanticLabel: category.isViewerCategory
          ? '${category.name}, sua categoria'
          : category.name,
      child: Container(
        constraints: const BoxConstraints(minHeight: _minTouch),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.onSurface
              : colors.onSurface.withValues(alpha: 0.08),
          borderRadius: AppRadii.pillAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (category.isViewerCategory) ...[
              Icon(Icons.person_outline_rounded, size: 16, color: ink),
              const SizedBox(width: 6),
            ],
            Text(category.name, maxLines: 1, style: _labelStyle(ink)),
          ],
        ),
      ),
    );
  }
}

class _ProgressNote extends StatelessWidget {
  const _ProgressNote({required this.text, required this.barsNote});

  final String text;
  final String? barsNote;

  @override
  Widget build(BuildContext context) => Text(
    [text, ?barsNote].where((line) => line.isNotEmpty).join('\n'),
    style: seasonRankText(12, 16, FontWeight.w500, posterSecondary(context)),
  );
}

/// Seletor de dois lados. O `NexaSegmentedControl` ocupa a largura toda e
/// marca em laranja; aqui ele divide a linha com a nota e fica neutro.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.teamsLabel,
    required this.showsAthletes,
    required this.onChanged,
  });

  final String teamsLabel;
  final bool showsAthletes;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      color: context.themeColors.surfaceCard,
      borderRadius: AppRadii.pillAll,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _side(context, teamsLabel, isAthletes: false),
        _side(context, 'Atletas', isAthletes: true),
      ],
    ),
  );

  Widget _side(BuildContext context, String label, {required bool isAthletes}) {
    final colors = context.themeColors;
    final isOn = showsAthletes == isAthletes;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return PosterPressable(
      onTap: () => onChanged(isAthletes),
      selected: isOn,
      semanticLabel: 'Ver por ${label.toLowerCase()}',
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : _stateDuration,
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: _minTouch),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: isOn
              ? seasonRankSelectedFill(colors)
              : seasonRankSelectedFill(colors).withValues(alpha: 0),
          borderRadius: AppRadii.pillAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              style: _labelStyle(
                isOn ? colors.onSurface : posterSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle _labelStyle(Color color) =>
    seasonRankText(13, 20, FontWeight.w600, color);
