import 'package:flutter/material.dart';

import '../../../../../core/ui/app_status_views.dart';
import '../../../domain/discovery_spotlight_models.dart';

/// Recorte sem resultado: entra no lugar do palco e da lista.
class SpotlightEmptyState extends StatelessWidget {
  const SpotlightEmptyState({
    super.key,
    required this.segment,
    required this.topInset,
    this.onClear,
  });

  final DiscoveryListSegment segment;

  /// Altura da barra superior, com a área segura de cima.
  final double topInset;

  /// Volta filtros e busca ao padrão. Nulo quando não há nenhum ativo.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final isLeagues = segment == DiscoveryListSegment.leagues;
    final onClear = this.onClear;
    return SpotlightCenteredState(
      topInset: topInset,
      child: AppEmptyView(
        icon: isLeagues ? Icons.flag_outlined : Icons.emoji_events_outlined,
        title:
            isLeagues ? 'Nenhuma liga encontrada' : 'Nenhum torneio encontrado',
        subtitle: onClear == null
            ? 'Quando houver novidade, ela aparece aqui.'
            : 'Nenhum resultado com esses filtros.',
        actionLabel: onClear == null ? null : 'Limpar filtros',
        onAction: onClear,
      ),
    );
  }
}

/// Centraliza um estado (vazio, erro) entre a barra superior e o teclado, e
/// rola quando ele não cabe.
class SpotlightCenteredState extends StatelessWidget {
  const SpotlightCenteredState({
    super.key,
    required this.topInset,
    required this.child,
  });

  final double topInset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(top: topInset, bottom: bottom),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        ),
      ),
    );
  }
}
