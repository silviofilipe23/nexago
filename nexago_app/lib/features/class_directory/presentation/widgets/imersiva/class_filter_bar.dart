import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/peladas_glass.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_glass.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_directory.dart';
import 'class_chip.dart';
import 'class_header_metrics.dart';
import 'class_look.dart';
import 'class_stage_photo.dart' show ClassStagePhoto, classStageArt;

/// O topo que fica preso: o segmentado e as linhas de chips, sobre o vidro que
/// aparece quando eles encostam na barra.
class ClassFilterBar extends StatelessWidget {
  const ClassFilterBar({
    super.key,
    required this.metrics,
    required this.kind,
    required this.onKind,
    required this.sports,
    required this.quick,
  });

  final ClassHeaderMetrics metrics;
  final ClassProviderKind? kind;
  final ValueChanged<ClassProviderKind?> onKind;

  /// Vazia com um esporte só: não há o que escolher.
  final List<Widget> sports;
  final List<Widget> quick;

  @override
  Widget build(BuildContext context) {
    final rowPadding = EdgeInsets.only(
      left: metrics.margins.left + ClassLook.gutter,
      right: metrics.margins.right + 30,
    );
    return SliverPersistentHeader(
      pinned: true,
      delegate: _PinnedDelegate(
        metrics: metrics,
        filters: MediaQuery.withClampedTextScaling(
          maxScaleFactor: ClassHeaderMetrics.maxTextScale,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: metrics.margins.copyWith(top: 0, bottom: 0) +
                    const EdgeInsets.symmetric(horizontal: ClassLook.gutter),
                child: _Segments(selected: kind, onChanged: onKind),
              ),
              const SizedBox(height: ClassHeaderMetrics.rowsGap),
              for (final row in [if (sports.isNotEmpty) sports, quick])
                SizedBox(
                  height: ClassHeaderMetrics.rowHeight,
                  child: ClassChipRow(padding: rowPadding, children: row),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinnedDelegate extends SliverPersistentHeaderDelegate {
  const _PinnedDelegate({required this.metrics, required this.filters});

  final ClassHeaderMetrics metrics;
  final Widget filters;

  @override
  double get maxExtent => metrics.openExtent;

  @override
  double get minExtent => metrics.pinnedExtent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Segura o toque: o card que passa por baixo do vidro não pode
            // abrir sem querer.
            AbsorbPointer(
                child: _Glass(
              strength: metrics.glass(shrinkOffset),
              photoHeight: metrics.photoHeight,
            )),
            Positioned(
              left: 0,
              right: 0,
              top: metrics.filtersTopAt(shrinkOffset),
              child: filters,
            ),
          ],
        ),
      );

  @override
  bool shouldRebuild(_PinnedDelegate old) =>
      old.metrics != metrics || old.filters != filters;
}

/// O vidro da barra, com um resto da foto dentro dele no escuro. A força entra
/// no desfoque e nas cores: dentro de uma camada com opacidade o filtro não
/// enxerga o fundo.
class _Glass extends StatelessWidget {
  const _Glass({required this.strength, required this.photoHeight});

  final double strength;
  final double photoHeight;

  /// A foto em poucos pixels, esticada: o borrão do desenho sem outro filtro.
  static const int _pixels = 10;
  static const double _photo = 0.20;
  static const double _photoTop = -60;
  static const Color _warm = Color(0xFFFFD8FF);

  @override
  Widget build(BuildContext context) {
    if (strength <= 0) return const SizedBox.expand();
    final colors = context.themeColors;
    Color faded(Color c) => c.withValues(alpha: c.a * strength);
    return ClipRect(
      child: BackdropFilter(
        key: const Key('class-directory-bar'),
        filter: PeladasGlass.blur(strength),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: faded(ClassLook.bar(colors)),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (colors.isDark)
                Positioned(
                  left: 0,
                  right: 0,
                  top: _photoTop,
                  height: photoHeight,
                  child: Image.asset(
                    classStageArt,
                    cacheWidth: _pixels,
                    fit: BoxFit.cover,
                    alignment: ClassStagePhoto.framing,
                    filterQuality: FilterQuality.high,
                    // Puxa o dourado da foto para o laranja da marca.
                    color: _warm,
                    colorBlendMode: BlendMode.modulate,
                    opacity: AlwaysStoppedAnimation(_photo * strength),
                    excludeFromSemantics: true,
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: faded(ClassLook.barLine(colors)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Todos · Arenas · CTs · Professores, num trilho de vidro. Cada opção tem a
/// largura do seu texto, na proporção do desenho.
class _Segments extends StatelessWidget {
  const _Segments({required this.selected, required this.onChanged});

  final ClassProviderKind? selected;
  final ValueChanged<ClassProviderKind?> onChanged;

  static const _items = [
    (null, 'Todos', 78),
    (ClassProviderKind.arena, 'Arenas', 84),
    (ClassProviderKind.center, 'CTs', 62),
    (ClassProviderKind.professor, 'Professores', 126),
  ];
  static const double _inset = 4;
  static const Duration _slide = Duration(milliseconds: 280);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final total = _items.fold(0, (sum, item) => sum + item.$3);

    return SizedBox(
      height: ClassHeaderMetrics.segmentsHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final unit = (constraints.maxWidth - 2 * _inset) / total;
          final index = _items.indexWhere((item) => item.$1 == selected);
          final before =
              _items.take(index).fold(0, (sum, item) => sum + item.$3);

          return Stack(
            fit: StackFit.expand,
            children: [
              JogarGlass(
                radius: AppRadii.pill,
                light: colors.isDark ? 0 : 1,
                child: const SizedBox.expand(),
              ),
              AnimatedPositioned(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : _slide,
                curve: ClassLook.curve,
                left: _inset + before * unit,
                width: _items[index].$3 * unit,
                top: _inset,
                bottom: _inset,
                child: const _Thumb(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _inset),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (kind, label, width) in _items)
                      Expanded(
                        flex: width,
                        child: SumulaPressable(
                          label: label,
                          selected: kind == selected,
                          onTap: () {
                            if (kind != selected) onChanged(kind);
                          },
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: SumulaType.sora(
                                  13.5,
                                  line: 18,
                                  weight: FontWeight.w700,
                                  spacing: -0.3,
                                  color: kind == selected
                                      ? JogarLook.onBrand
                                      : colors.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb();

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: JogarEdgeLight(
          radius: AppRadii.pillAll,
          top: AppColors.white.withValues(alpha: 0.38),
          bottom: AppColors.white.withValues(alpha: 0),
          reach: 18,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.brand,
            borderRadius: AppRadii.pillAll,
            boxShadow: [
              BoxShadow(
                color: AppColors.brand.withValues(alpha: 0.7),
                offset: const Offset(0, 6),
                blurRadius: 16,
                spreadRadius: -6,
              ),
            ],
          ),
        ),
      );
}
