import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_group_standings_logic.dart';
import '../focus_palette.dart';

/// A pílula A | B | C que escolhe o grupo. O do atleta tem um ponto laranja,
/// para ele achar o caminho de volta depois de espiar os outros.
class FocusStandingsGroupChips extends StatefulWidget {
  const FocusStandingsGroupChips({
    super.key,
    required this.groups,
    required this.selectedIndex,
    required this.athletePoolId,
    required this.onSelected,
  });

  final List<TournamentPoolStandingsGroup> groups;
  final int selectedIndex;
  final String athletePoolId;
  final ValueChanged<int> onSelected;

  @override
  State<FocusStandingsGroupChips> createState() =>
      _FocusStandingsGroupChipsState();
}

class _FocusStandingsGroupChipsState extends State<FocusStandingsGroupChips> {
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal(animate: false);
  }

  @override
  void didUpdateWidget(FocusStandingsGroupChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) _reveal(animate: true);
  }

  /// Com muitos grupos a pílula rola: o escolhido (de início, o do atleta) não
  /// pode ficar fora dela.
  void _reveal({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (!mounted || target == null) return;
      // Só na horizontal: `Scrollable.ensureVisible` rolaria também a seção.
      Scrollable.of(target).position.ensureVisible(
        target.findRenderObject()!,
        alignment: 0.5,
        duration: animate && !MediaQuery.disableAnimationsOf(context)
            ? AppMotion.base
            : Duration.zero,
        curve: AppMotion.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadii.pillAll,
      child: ColoredBox(
        color: AppColors.surfaceRaised,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (index, group) in widget.groups.indexed)
                KeyedSubtree(
                  key: index == widget.selectedIndex ? _selectedKey : null,
                  child: _tab(context, index, group),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    int index,
    TournamentPoolStandingsGroup group,
  ) {
    final selected = index == widget.selectedIndex;
    final isMine = group.poolId == widget.athletePoolId;
    final letter = _groupLetter(group);

    return Semantics(
      key: ValueKey('focus-group-tab-$letter'),
      button: true,
      selected: selected,
      label: isMine ? 'Grupo $letter, o seu' : 'Grupo $letter',
      excludeSemantics: true,
      onTap: () => widget.onSelected(index),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelected(index),
        child: ConstrainedBox(
          // O segmento é desenhado com 40; o toque pega a pílula inteira.
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.fast,
              curve: AppMotion.curve,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
              decoration: BoxDecoration(
                color: selected ? FocusPalette.track : Colors.transparent,
                borderRadius: AppRadii.pillAll,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    letter,
                    maxLines: 1,
                    style: AppTypography.soraRegular(
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected
                          ? AppColors.onSurface
                          : AppColors.onSurfaceMuted,
                    ),
                  ),
                  if (isMine)
                    const Positioned(
                      bottom: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(dimension: 4),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _groupLetter(TournamentPoolStandingsGroup group) {
    final label = group.poolLabel.trim();
    if (label.toLowerCase().startsWith('grupo ')) {
      return label.split(' ').last.toUpperCase();
    }
    return (group.poolId.isNotEmpty ? group.poolId : label).toUpperCase();
  }
}
