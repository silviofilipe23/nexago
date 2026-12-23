import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../tournament_poster/poster_atoms.dart';
import 'album_palette.dart';

/// O que a grade mostra.
enum AlbumMode {
  /// Um bloco por inscrição.
  teams,

  /// Um disco por atleta.
  people,
}

/// Controle de dois lados ("Duplas | Atletas") com o polegar que desliza.
class AlbumModeToggle extends StatelessWidget {
  const AlbumModeToggle({
    super.key,
    required this.unitLabel,
    required this.mode,
    required this.onChanged,
  });

  static const double width = 184;

  /// Alvo de toque; o trilho desenhado é um pouco mais baixo.
  static const double height = 44;

  static const String _peopleLabel = 'Atletas';
  static const double _trackInset = 2;
  static const double _thumbInset = 2;
  static const BorderRadius _thumbRadius = BorderRadius.all(
    Radius.circular(10),
  );

  /// "Duplas", "Equipes".
  final String unitLabel;
  final AlbumMode mode;

  /// Só avisa quando o lado muda.
  final ValueChanged<AlbumMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: _trackInset),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.isDark ? palette.tile : palette.disc,
                borderRadius: AppRadii.mdAll,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _thumbInset,
              vertical: _trackInset + _thumbInset,
            ),
            child: _thumb(context, palette),
          ),
          Row(
            children: [
              Expanded(child: _side(palette, AlbumMode.teams, unitLabel)),
              Expanded(child: _side(palette, AlbumMode.people, _peopleLabel)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _thumb(BuildContext context, AlbumPalette palette) {
    return AnimatedAlign(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.base,
      curve: AppMotion.curve,
      alignment: mode == AlbumMode.teams
          ? Alignment.centerLeft
          : Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.5,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _thumbColor(palette),
            borderRadius: _thumbRadius,
            boxShadow: palette.isDark ? null : _lightShadow,
          ),
        ),
      ),
    );
  }

  static const double _darkThumbAlpha = 0.17;
  static final List<BoxShadow> _lightShadow = [
    BoxShadow(
      color: AppColors.black.withValues(alpha: 0.12),
      offset: const Offset(0, 1),
      blurRadius: 4,
    ),
  ];

  /// No escuro, mais claro que o trilho; no claro, o branco dos blocos.
  static Color _thumbColor(AlbumPalette palette) => palette.isDark
      ? Color.alphaBlend(
          palette.ink.withValues(alpha: _darkThumbAlpha),
          palette.tile,
        )
      : palette.tile;

  Widget _side(AlbumPalette palette, AlbumMode side, String label) {
    final selected = side == mode;
    return PosterPressable(
      semanticLabel: label,
      selected: selected,
      onTap: () {
        if (!selected) onChanged(side);
      },
      child: SizedBox(
        height: height,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selected ? palette.ink : palette.inkSoft,
                  height: 20 / 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
