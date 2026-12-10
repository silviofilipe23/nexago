import 'package:flutter/material.dart';

import 'nexa_breakpoints.dart';

/// [Scaffold] das cascas com abas (atleta, arena, organizador, professor…).
///
/// No celular é um `Scaffold` comum com a barra em [bottomNavigationBar]. Em
/// janela larga (ver [NexaBreakpoints.usesNavigationRail]) a MESMA barra vai
/// para a esquerda: a `NexaBottomNavBar` percebe pelo [NexaNavRailScope] que
/// está na lateral e se desenha como `NexaNavigationRail`. Assim cada casca só
/// troca `Scaffold` por `NexaShellScaffold`, sem repetir a lista de abas.
class NexaShellScaffold extends StatelessWidget {
  const NexaShellScaffold({
    super.key,
    required this.body,
    this.bottomNavigationBar,
    this.backgroundColor,
    this.extendBody = false,
  });

  final Widget body;

  /// A barra da casca, ou `null` nas rotas que a escondem.
  final Widget? bottomNavigationBar;
  final Color? backgroundColor;

  /// Só vale para a barra inferior (a cápsula flutua sobre o conteúdo).
  final bool extendBody;

  static const _contentKey = ValueKey('nexa-shell-content');

  @override
  Widget build(BuildContext context) {
    final nav = bottomNavigationBar;
    final rail = nav != null &&
        NexaBreakpoints.usesNavigationRail(MediaQuery.sizeOf(context));

    // A árvore tem a mesma forma nos dois modos (o conteúdo sempre no
    // `Expanded` com chave): redimensionar a janela do iPad troca a barra de
    // lugar sem desmontar as abas nem perder rolagem e rotas empilhadas.
    return NexaNavRailScope(
      hasRail: rail,
      isRailSlot: false,
      child: Scaffold(
        backgroundColor: backgroundColor,
        extendBody: extendBody && !rail,
        bottomNavigationBar: rail ? null : nav,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (rail)
              NexaNavRailScope(hasRail: true, isRailSlot: true, child: nav),
            Expanded(
              key: _contentKey,
              child: MediaQuery.removePadding(
                context: context,
                // A barra lateral já consumiu a área segura da esquerda.
                removeLeft: rail,
                child: body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Diz à barra e ao conteúdo de uma casca onde a navegação está.
class NexaNavRailScope extends InheritedWidget {
  const NexaNavRailScope({
    super.key,
    required this.hasRail,
    required this.isRailSlot,
    required super.child,
  });

  /// A casca está com a barra lateral (o conteúdo não tem barra embaixo).
  final bool hasRail;

  /// Este ramo É a barra lateral: a `NexaBottomNavBar` aqui dentro se desenha
  /// na vertical. Fica `false` no conteúdo, então uma barra inferior própria
  /// de alguma tela continua inferior.
  final bool isRailSlot;

  static NexaNavRailScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NexaNavRailScope>();

  /// A barra aqui deve se desenhar como barra lateral.
  static bool isRailSlotOf(BuildContext context) =>
      maybeOf(context)?.isRailSlot ?? false;

  /// O conteúdo está numa casca com barra lateral (sem folga embaixo).
  static bool hasRailOf(BuildContext context) =>
      maybeOf(context)?.hasRail ?? false;

  @override
  bool updateShouldNotify(NexaNavRailScope oldWidget) =>
      hasRail != oldWidget.hasRail || isRailSlot != oldWidget.isRailSlot;
}
