import 'package:flutter/widgets.dart';

import '../../../professor_mode/presentation/professor_shell_page.dart'
    show professorShellBottomPadding;

/// Marca uma tela montada como aba do modo Centro (`/centro`): sem o voltar e
/// com espaço no fim da lista para a barra flutuante.
class CenterModeTabScope extends InheritedWidget {
  const CenterModeTabScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CenterModeTabScope>() != null;

  @override
  bool updateShouldNotify(CenterModeTabScope oldWidget) => false;
}

/// Padding das listas das telas do centro (aba ou tela empilhada). [inset]
/// é a folga que centraliza a lista na coluna de leitura do tablet.
EdgeInsets centerListPadding(BuildContext context, {double inset = 0}) =>
    EdgeInsets.fromLTRB(
  20 + inset,
  8,
  20 + inset,
  CenterModeTabScope.of(context) ? professorShellBottomPadding(context) : 40,
);
