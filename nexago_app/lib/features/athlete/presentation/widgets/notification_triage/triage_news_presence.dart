import 'package:flutter/material.dart';

import 'triage_news_reveal.dart';

/// Um item da lista, inclusive o que já saiu e ainda está fechando.
@immutable
class TriagePresent<T> {
  const TriagePresent({
    required this.item,
    required this.key,
    this.isPresent = true,
    this.isNew = false,
  });

  final T item;
  final String key;

  /// `false`: saiu do modelo; está só terminando a animação.
  final bool isPresent;

  /// Chegou com a lista já na tela: entra animado.
  final bool isNew;
}

/// Segura na tela, pelo tempo da saída, os itens que sumiram do modelo.
///
/// O modelo muda de uma vez (dispensar, filtrar, desfazer); quem desenha
/// precisa de um instante para fechar o buraco.
class TriageNewsPresence<T> extends StatefulWidget {
  const TriageNewsPresence({
    super.key,
    required this.items,
    required this.keyOf,
    required this.builder,
  });

  final List<T> items;
  final String Function(T item) keyOf;
  final Widget Function(BuildContext context, List<TriagePresent<T>> items)
  builder;

  @override
  State<TriageNewsPresence<T>> createState() => _TriageNewsPresenceState<T>();
}

class _TriageNewsPresenceState<T> extends State<TriageNewsPresence<T>>
    with SingleTickerProviderStateMixin {
  /// Um pouco mais longo que a saída, para ninguém ser cortado no fim.
  late final AnimationController _settling = AnimationController(
    vsync: this,
    duration: TriageNewsReveal.duration + const Duration(milliseconds: 40),
  )..addStatusListener(_onSettled);

  late List<TriagePresent<T>> _shown = _fresh();

  List<TriagePresent<T>> _fresh() => [
    for (final item in widget.items)
      TriagePresent(item: item, key: widget.keyOf(item)),
  ];

  void _onSettled(AnimationStatus status) {
    if (status == AnimationStatus.completed) setState(() => _shown = _fresh());
  }

  @override
  void didUpdateWidget(TriageNewsPresence<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (MediaQuery.disableAnimationsOf(context)) {
      _settling.reset();
      _shown = _fresh();
      return;
    }
    final before = {for (final entry in _shown) entry.key: entry};
    final merged = _merge(before);
    final hasChanged =
        merged.length != before.length ||
        merged.any((entry) => before[entry.key]?.isPresent != entry.isPresent);
    _shown = merged;
    if (hasChanged) _settling.forward(from: 0);
  }

  /// Os de agora, com quem saiu ainda no lugar em que estava.
  List<TriagePresent<T>> _merge(Map<String, TriagePresent<T>> before) {
    final merged = [
      for (final entry in _fresh())
        TriagePresent(
          item: entry.item,
          key: entry.key,
          isNew: before[entry.key]?.isNew ?? true,
        ),
    ];
    final current = {for (final entry in merged) entry.key};
    String? previous;
    for (final old in _shown) {
      if (!current.contains(old.key)) {
        final after = merged.indexWhere((entry) => entry.key == previous);
        merged.insert(
          after + 1,
          TriagePresent(item: old.item, key: old.key, isPresent: false),
        );
      }
      previous = old.key;
    }
    return merged;
  }

  @override
  void dispose() {
    _settling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _shown);
}
