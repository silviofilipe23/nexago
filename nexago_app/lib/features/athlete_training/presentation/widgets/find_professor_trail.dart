import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../arena/domain/aulas/arena_class_logic.dart';
import '../../domain/public_professor.dart';
import 'find_professor_style.dart';

typedef _Stop = ({String label, int from, int count, double x});

/// Trilha dos professores na ordem da busca, agrupados por distância. Tocar
/// leva à carta; arrastar o dedo percorre todas.
class FindProfessorTrail extends StatelessWidget {
  const FindProfessorTrail({
    super.key,
    required this.professors,
    required this.index,
    required this.requested,
    required this.onSelect,
    this.hint,
  });

  final List<PublicProfessor> professors;
  final int index;
  final Set<String> requested;
  final ValueChanged<int> onSelect;

  /// Sem GPS, o convite para liberar a localização no lugar das distâncias.
  final String? hint;

  static const double _mini = 44;
  static const double _minGap = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) => _strip(context, colors, box.maxWidth),
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              hint!,
              key: const Key('find-professor-note'),
              style: AppTypography.bodyS.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: colors.onSurfaceMuted,
              ),
            ),
          ),
      ],
    );
  }

  Widget _strip(BuildContext context, AppThemeColors colors, double width) {
    final visible = width - 2 * FindProfessorMetrics.margin;
    final (stops, centers, length) = _measure(visible);
    final n = professors.length;
    final overflow = math.max(0.0, length - visible);
    double shiftAt(int i) => n > 1 ? overflow * i / (n - 1) : 0;

    void scrub(double dx) {
      final x = dx - FindProfessorMetrics.margin;
      var best = index;
      var distance = double.infinity;
      for (var i = 0; i < n; i++) {
        final d = (centers[i] - shiftAt(i) - x).abs();
        if (d < distance) {
          distance = d;
          best = i;
        }
      }
      if (best != index) onSelect(best);
    }

    final labels = stops.any((s) => s.label.isNotEmpty);
    final labelHeight = MediaQuery.textScalerOf(context).scale(16);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Trilha de professores',
      child: GestureDetector(
        key: const Key('find-professor-trail'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => scrub(d.localPosition.dx),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => LinearGradient(
            colors: const [
              Colors.transparent,
              Colors.black,
              Colors.black,
              Colors.transparent,
            ],
            stops: [0, 13 / width, 1 - 18 / width, 1],
          ).createShader(rect),
          child: ClipRect(
            child: SizedBox(
              height: _mini + 2 + (labels ? labelHeight : 0),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: shiftAt(index)),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.slow,
                curve: AppMotion.curve,
                builder: (_, shift, child) => Transform.translate(
                  offset: Offset(FindProfessorMetrics.margin - shift, 0),
                  child: child,
                ),
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 0,
                  maxWidth: math.max(length, visible),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (n > 1)
                        Positioned(
                          left: centers.first,
                          top: _mini / 2 - 1,
                          width: centers.last - centers.first,
                          height: 2,
                          child: ColoredBox(
                            color: colors.onSurface.withValues(alpha: 0.16),
                          ),
                        ),
                      for (var i = 0; i < n; i++)
                        Positioned(
                          left: centers[i] - _mini / 2,
                          top: 0,
                          child: _Mini(
                            key: Key(
                                'find-professor-mini-${professors[i].professorUid}'),
                            professor: professors[i],
                            selected: i == index,
                            requested:
                                requested.contains(professors[i].professorUid),
                            onTap: () => onSelect(i),
                          ),
                        ),
                      for (final s in stops)
                        if (s.label.isNotEmpty)
                          Positioned(
                            left: s.x - 2,
                            top: _mini + 2,
                            width: s.count * _mini + 4,
                            height: labelHeight,
                            child: ExcludeSemantics(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  s.label,
                                  style: AppTypography.mono(
                                    fontSize: 11.5,
                                    letterSpacing: -0.3,
                                    height: 16 / 11.5,
                                    color: index >= s.from &&
                                            index < s.from + s.count
                                        ? colors.onSurface
                                        : colors.onSurfaceMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Paradas (mesma distância, coladas), o centro de cada miniatura e o
  /// comprimento da trilha. Sobrando espaço, ele abre os vãos entre paradas.
  (List<_Stop>, List<double>, double) _measure(double visible) {
    final groups = <({String label, int from, int count})>[];
    for (final (i, p) in professors.indexed) {
      final label = findProfessorDistance(p);
      if (groups.isNotEmpty && groups.last.label == label) {
        final last = groups.removeLast();
        groups.add((label: label, from: last.from, count: last.count + 1));
      } else {
        groups.add((label: label, from: i, count: 1));
      }
    }
    final free = visible - professors.length * _mini;
    final gap =
        groups.length > 1 ? math.max(_minGap, free / (groups.length - 1)) : 0.0;
    final stops = <_Stop>[];
    final centers = <double>[];
    var x = 0.0;
    for (final g in groups) {
      stops.add((label: g.label, from: g.from, count: g.count, x: x));
      for (var k = 0; k < g.count; k++) {
        centers.add(x + k * _mini + _mini / 2);
      }
      x += g.count * _mini + gap;
    }
    return (stops, centers, x - gap);
  }
}

class _Mini extends StatelessWidget {
  const _Mini({
    super.key,
    required this.professor,
    required this.selected,
    required this.requested,
    required this.onTap,
  });

  final PublicProfessor professor;
  final bool selected;
  final bool requested;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : AppMotion.base;
    final distance = findProfessorDistance(professor);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: [
        professor.name,
        if (distance.isNotEmpty) distance,
        if (requested) 'contato pedido',
      ].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: FindProfessorTrail._mini,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedScale(
                  scale: selected ? 1.14 : 1,
                  duration: duration,
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: duration,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? colors.onSurface : colors.deckMini,
                      border: Border.all(color: colors.canvas, width: 4),
                    ),
                    child: Text(
                      arenaClassInitials(professor.name),
                      textScaler: TextScaler.noScaling,
                      style: AppTypography.soraRegular(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        color: selected ? colors.canvas : colors.onSurfaceMuted,
                      ),
                    ),
                  ),
                ),
              ),
              if (requested)
                Positioned(
                  right: 1,
                  top: 1,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.pending,
                      border: Border.all(color: colors.canvas, width: 2),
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
