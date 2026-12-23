import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';
import 'poster_category_card.dart';

/// Categorias em cartões que deslizam; tocar em uma prepara a inscrição.
class PosterCategoryRail extends StatelessWidget {
  const PosterCategoryRail({
    super.key,
    required this.categories,
    required this.onToggle,
    required this.onDetails,
    this.onOpenAll,
  });

  final List<PosterCategory> categories;

  /// Marca ou desmarca (só chega categoria `selectable`).
  final ValueChanged<PosterCategory> onToggle;

  /// Abre a folha da categoria.
  final ValueChanged<PosterCategory> onDetails;
  final VoidCallback? onOpenAll;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final canPick = categories.any((c) => c.selectable);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterSectionHeader(
          title: 'Categorias',
          onTap: onOpenAll,
          semanticLabel: 'Ver todas as categorias',
          subtitle: canPick ? 'Escolha a sua para se inscrever.' : null,
        ),
        const SizedBox(height: 12),
        if (categories.length == 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: PosterCategoryCard(
              category: categories.single,
              onToggle: () => onToggle(categories.single),
              onDetails: () => onDetails(categories.single),
            ),
          )
        else
          _SnapRail(
            categories: categories,
            onToggle: onToggle,
            onDetails: onDetails,
          ),
      ],
    );
  }
}

class _SnapRail extends StatefulWidget {
  const _SnapRail({
    required this.categories,
    required this.onToggle,
    required this.onDetails,
  });

  final List<PosterCategory> categories;
  final ValueChanged<PosterCategory> onToggle;
  final ValueChanged<PosterCategory> onDetails;

  @override
  State<_SnapRail> createState() => _SnapRailState();
}

class _SnapRailState extends State<_SnapRail> {
  static const double _cardWidth = 304;
  static const double _gap = 12;

  /// Quanto do próximo cartão aparece, no mínimo.
  static const double _minPeek = 24;
  static const Duration _bringDuration = Duration(milliseconds: 280);

  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// O cartão tocado encosta na margem, para ser visto inteiro.
  void _bringToStart(int index, double extent) {
    if (!_controller.hasClients) return;
    final target = math.min(
      index * extent,
      _controller.position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(target);
      return;
    }
    unawaited(
      _controller.animateTo(
        target,
        duration: _bringDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.categories;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room =
            constraints.maxWidth - AppSpacing.screenH - _gap - _minPeek;
        final width = math.min(_cardWidth, room);
        final extent = width + _gap;
        return SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          physics: _SnapPhysics(itemExtent: extent),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          // Todos os cartões com a altura do mais alto, sem número fixo: ela
          // acompanha o texto grande e o nome em duas linhas.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, category) in categories.indexed) ...[
                  if (index > 0) const SizedBox(width: _gap),
                  SizedBox(
                    width: width,
                    child: PosterCategoryCard(
                      category: category,
                      onToggle: () {
                        _bringToStart(index, extent);
                        widget.onToggle(category);
                      },
                      onDetails: () => widget.onDetails(category),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Para sempre com um cartão encostado na margem ([PageScrollPhysics] faz
/// isso só com páginas da largura da tela).
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({required this.itemExtent, super.parent});

  final double itemExtent;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(itemExtent: itemExtent, parent: buildParent(ancestor));

  double _targetFor(ScrollMetrics position, double velocity, double minFling) {
    final item = position.pixels / itemExtent;
    final next = velocity > minFling
        ? item.floor() + 1
        : velocity < -minFling
        ? item.ceil() - 1
        : item.round();
    return (next * itemExtent).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = _targetFor(position, velocity, tolerance.velocity);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
