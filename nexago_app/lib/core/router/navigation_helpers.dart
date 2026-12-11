import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Volta uma tela ou navega para [fallbackLocation].
///
/// Ignora [StateError] quando o pop já está em andamento (duplo toque ou gesto
/// do sistema + botão), evitando "Future already completed" do go_router.
void popOrGo(BuildContext context, String fallbackLocation) {
  final router = GoRouter.of(context);
  if (!router.canPop()) {
    router.go(fallbackLocation);
    return;
  }
  try {
    router.pop();
  } on StateError {
    // Route match já completado — pop redundante.
  }
}

/// Voltar para a barra de uma tela que pode ser a única da pilha (aberta
/// pelo toque no push, com `go`). Sem botão, a barra não mostra voltar nenhum
/// e a pessoa fica presa. Com tela anterior devolve `null`: a barra mantém o
/// voltar padrão de quem entrou por dentro do app.
Widget? rootBackButton(BuildContext context, String fallbackLocation) {
  final router = GoRouter.maybeOf(context);
  if (router == null || router.canPop()) return null;
  return IconButton(
    tooltip: 'Voltar',
    icon: const Icon(Icons.arrow_back_rounded),
    onPressed: () => popOrGo(context, fallbackLocation),
  );
}
