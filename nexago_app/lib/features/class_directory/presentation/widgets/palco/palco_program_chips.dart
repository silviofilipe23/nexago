import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_directory.dart';
import '../imersiva/class_chip.dart' show ClassChipRow, ClassChipRowState;
import '../imersiva/class_look.dart';
import 'palco_look.dart';

/// Programas do CT, com "Todos" na frente. Rola de lado e o chip tocado vem
/// para a vista, como os filtros da lista.
class PalcoProgramChips extends StatelessWidget {
  const PalcoProgramChips({
    super.key,
    required this.programs,
    required this.selected,
    required this.onChanged,
    required this.tone,
    this.padding = EdgeInsets.zero,
  });

  final List<DirectoryProgram> programs;

  /// `null` = todos.
  final String? selected;
  final ValueChanged<String?> onChanged;
  final ClassOriginTone tone;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Programas',
        child: ClassChipRow(
          padding: padding,
          children: [
            _Chip(
              label: 'Todos',
              selected: selected == null,
              tone: tone,
              onTap: () => onChanged(null),
            ),
            for (final p in programs)
              _Chip(
                key: Key('class-program-${p.programId}'),
                label: p.name,
                selected: selected == p.programId,
                tone: tone,
                onTap: () => onChanged(p.programId),
              ),
          ],
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.tone,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final ClassOriginTone tone;
  final VoidCallback onTap;

  static const double _height = 36;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SumulaPressable(
      label: label,
      selected: selected,
      onTap: () {
        if (!selected) onTap();
        context.findAncestorStateOfType<ClassChipRowState>()?.reveal(context);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: PalcoLook.minTarget),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: CustomPaint(
            foregroundPainter: selected
                ? null
                : PalcoLook.edge(
                    colors,
                    radius: _height / 2,
                    top: 0.12,
                    bottom: 0.05,
                  ),
            child: AnimatedContainer(
              duration: PalcoLook.motion(context, PalcoLook.fade),
              constraints: const BoxConstraints(minHeight: _height),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? tone.base : PalcoLook.control(colors),
                borderRadius: AppRadii.pillAll,
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  style: SumulaType.sora(
                    12.5,
                    line: 16,
                    weight: FontWeight.w600,
                    spacing: -0.1,
                    color: selected ? PalcoLook.onTone : colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
