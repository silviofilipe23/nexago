import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arena/domain/aulas/arena_class.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/peladas_glass.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaTextScale, SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_directory.dart';
import '../../../domain/class_directory_logic.dart';
import 'class_chip.dart';
import 'class_look.dart';

/// Abre a folha de filtros. Devolve os filtros aplicados, ou `null` se ela foi
/// fechada sem aplicar.
Future<DirectoryFilters?> showClassFiltersSheet(
  BuildContext context, {
  required DirectoryFilters initial,
  required List<ClassProvider> all,
}) =>
    showModalBottomSheet<DirectoryFilters>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: JogarLook.ground.withValues(alpha: 0.5),
      barrierLabel: 'Fechar filtros',
      constraints: const BoxConstraints(maxWidth: 560),
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: Duration(milliseconds: 380),
              curve: Cubic(0.2, 0.9, 0.25, 1),
              reverseDuration: Duration(milliseconds: 260),
            ),
      builder: (_) => SumulaTextScale(
        child: ClassDirectoryFiltersSheet(initial: initial, all: all),
      ),
    );

/// H3 · Filtros: tipo, nível da turma, distância e período. O botão diz
/// quantos locais e professores sobram antes de aplicar.
class ClassDirectoryFiltersSheet extends StatefulWidget {
  const ClassDirectoryFiltersSheet({
    super.key,
    required this.initial,
    required this.all,
  });

  final DirectoryFilters initial;
  final List<ClassProvider> all;

  @override
  State<ClassDirectoryFiltersSheet> createState() =>
      _ClassDirectoryFiltersSheetState();
}

class _ClassDirectoryFiltersSheetState
    extends State<ClassDirectoryFiltersSheet> {
  late DirectoryFilters _f = widget.initial;

  static const double _padding = 18;

  void _set(DirectoryFilters f) => setState(() => _f = f);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final result = filterDirectory(widget.all, _f);
    final places =
        result.where((i) => i.kind != ClassProviderKind.professor).length;
    final profs = result.length - places;
    final cta = result.isEmpty
        ? 'Nenhum resultado'
        : 'Ver $places ${places == 1 ? 'local' : 'locais'} e '
            '$profs ${profs == 1 ? 'professor' : 'professores'}';
    final soft =
        colors.isDark ? const Color(0xFFC4C4CC) : colors.onSurfaceMuted;

    return _SheetSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.34),
                borderRadius: AppRadii.pillAll,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_padding + 4, 9, _padding, 12),
            child: Semantics(
              header: true,
              child: Text(
                'Filtros',
                style: SumulaType.sora(
                  24,
                  line: 32,
                  weight: FontWeight.w800,
                  spacing: -0.9,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: _padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Group(
                    title: 'Mostrar',
                    top: 6,
                    children: [
                      for (final (k, l) in const [
                        (null, 'Todos'),
                        (ClassProviderKind.arena, 'Arenas'),
                        (ClassProviderKind.center, 'CTs'),
                        (
                          ClassProviderKind.professor,
                          'Professores independentes',
                        ),
                      ])
                        _chip(
                          l,
                          selected: _f.kind == k,
                          onTap: () => _set(_f.copyWith(kind: () => k)),
                        ),
                    ],
                  ),
                  _Group(
                    title: 'Nível da turma',
                    children: [
                      for (final l in kDirectoryLevels)
                        _chip(
                          l.label,
                          key: Key('class-directory-level-${l.id}'),
                          selected: _f.levels.contains(l.id),
                          onTap: () => _set(
                            _f.copyWith(levels: _toggle(_f.levels, l.id)),
                          ),
                        ),
                    ],
                  ),
                  _Group(
                    title: 'Distância',
                    children: [
                      for (final km in kDirectoryDistances)
                        _chip(
                          km == null ? 'Qualquer' : '${km.toInt()} km',
                          selected: _f.maxKm == km,
                          onTap: () => _set(_f.copyWith(maxKm: () => km)),
                        ),
                    ],
                  ),
                  _Group(
                    title: 'Período',
                    children: [
                      for (final p in DirectoryPeriod.values)
                        _chip(
                          p.label,
                          selected: _f.periods.contains(p),
                          onTap: () => _set(
                            _f.copyWith(periods: _toggle(_f.periods, p)),
                          ),
                        ),
                    ],
                  ),
                  if (_f.maxKm != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                      child: Text(
                        'Centros de treinamento ainda não têm localização no '
                        'mapa: com distância ligada, eles saem da lista.',
                        style: SumulaType.sora(12, line: 18, color: soft),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_padding, 16, _padding, 0),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  child: _SheetButton(
                    key: const Key('class-directory-filters-clear'),
                    label: 'Limpar',
                    primary: false,
                    onTap: () => _set(
                      DirectoryFilters(
                        sport: _f.sport,
                        withOpening: _f.withOpening,
                        freeTrial: _f.freeTrial,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SheetButton(
                    key: const Key('class-directory-filters-apply'),
                    label: cta,
                    primary: true,
                    onTap: () => Navigator.of(context).pop(_f),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _chip(
    String label, {
    Key? key,
    required bool selected,
    required VoidCallback onTap,
  }) =>
      ClassChip(
        key: key,
        label: label,
        selected: selected,
        onTap: onTap,
        height: 38,
        target: 46,
        padding: 11.5,
        spacing: -0.35,
      );

  static Set<T> _toggle<T>(Set<T> s, T v) =>
      s.contains(v) ? ({...s}..remove(v)) : {...s, v};
}

/// A folha solta, de vidro, a 8 pontos das bordas da tela.
class _SheetSurface extends StatelessWidget {
  const _SheetSurface({required this.child});

  final Widget child;

  static const double _margin = 8;
  static const double _bottomPadding = 18;
  static const BorderRadius _radius = BorderRadius.all(Radius.circular(38));

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // Acima da barra do sistema, sem somar as duas folgas.
    final inset = MediaQuery.viewPaddingOf(context).bottom - _margin;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Padding(
        padding: const EdgeInsets.all(_margin),
        child: ClipRRect(
          borderRadius: _radius,
          child: BackdropFilter(
            filter: PeladasGlass.blur(1),
            child: CustomPaint(
              foregroundPainter: JogarEdgeLight(
                radius: _radius,
                top: AppColors.white.withValues(alpha: 0.34),
                bottom: colors.isDark
                    ? AppColors.white.withValues(alpha: 0.10)
                    : colors.onSurface.withValues(alpha: 0.12),
                reach: _radius.topLeft.y,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(color: ClassLook.sheet(colors)),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.3],
                      colors: [
                        ClassLook.sheetGlow(colors),
                        AppColors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: inset > _bottomPadding ? inset : _bottomPadding,
                    ),
                    child: child,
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

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children, this.top = 10});

  final String title;
  final double top;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                title.toUpperCase(),
                semanticsLabel: title,
                style: SumulaType.mono(
                  11,
                  line: 16,
                  spacing: 1.1,
                  color: ClassLook.quiet(context.themeColors),
                ),
              ),
            ),
            const SizedBox(height: 4),
            // O alvo de cada pílula já traz a folga entre as linhas.
            Wrap(spacing: 5, children: children),
          ],
        ),
      );
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    super.key,
    required this.label,
    required this.primary,
    required this.onTap,
  });

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SumulaPressable(
      label: label,
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: primary
            ? JogarEdgeLight(
                radius: AppRadii.pillAll,
                top: AppColors.white.withValues(alpha: 0.38),
                bottom: AppColors.white.withValues(alpha: 0),
                reach: 27,
              )
            : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primary
                ? AppColors.brand
                : colors.onSurface.withValues(
                    alpha: colors.isDark ? 0.12 : 0.08,
                  ),
            borderRadius: AppRadii.pillAll,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: SumulaType.sora(
                14,
                line: 20,
                weight: primary ? FontWeight.w800 : FontWeight.w700,
                spacing: primary ? -0.4 : -0.3,
                color: primary ? JogarLook.onBrand : colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
