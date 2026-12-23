import 'package:flutter/material.dart';

import '../tournament_poster/poster_atoms.dart';

/// Um bloco ou atleta tocável: a resposta de toque do app mais a leitura de
/// tela. Sem [onTap] continua lido, mas não é botão.
class AlbumPressable extends StatelessWidget {
  const AlbumPressable({
    super.key,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.expanded,
  });

  final String semanticLabel;
  final VoidCallback? onTap;

  /// Aberto ou fechado, para o que cresce no lugar; nulo no resto.
  final bool? expanded;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: onTap != null,
    expanded: expanded,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: PosterPressable(onTap: onTap, child: child),
  );
}
