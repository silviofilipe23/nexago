import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'nexa_breakpoints.dart';

/// Limita a largura do conteúdo e o centraliza na horizontal.
///
/// No celular não muda nada (a tela é mais estreita que [maxWidth]); no
/// tablet impede que formulário, lista e texto estiquem de borda a borda.
/// Fundo e cabeçalhos com arte devem ficar FORA dele, ocupando a largura toda.
///
/// Para listas roláveis prefira [NexaReadableInset] ou [SliverNexaContentWidth]:
/// eles centralizam pelo `padding`, e a lateral vazia continua rolando a lista.
class NexaContentWidth extends StatelessWidget {
  const NexaContentWidth({
    super.key,
    required this.child,
    this.maxWidth = NexaBreakpoints.readableContentWidth,
  });

  final Widget child;
  final double maxWidth;

  /// Folga extra de CADA lado para centralizar uma coluna de [maxWidth] em
  /// [available]. Zero quando cabe (celular) ou quando a largura é infinita.
  static double insetFor(
    double available, {
    double maxWidth = NexaBreakpoints.readableContentWidth,
  }) {
    if (!available.isFinite) return 0;
    return math.max(0, (available - maxWidth) / 2);
  }

  @override
  Widget build(BuildContext context) {
    // Padding (e não Align): as restrições chegam ao filho como vieram, só
    // estreitadas na horizontal. No celular a folga é zero e nada muda —
    // nem um Column centralizado na vertical, nem um filho que estica.
    return LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: insetFor(constraints.maxWidth, maxWidth: maxWidth),
        ),
        child: child,
      ),
    );
  }
}

/// Entrega ao [builder] a folga lateral extra ([NexaContentWidth.insetFor])
/// do espaço onde ele está, para somar ao `padding` horizontal de uma lista:
///
/// ```dart
/// NexaReadableInset(
///   builder: (context, inset) => ListView(
///     padding: EdgeInsets.fromLTRB(20 + inset, 8, 20 + inset, 40),
///     children: ...,
///   ),
/// )
/// ```
class NexaReadableInset extends StatelessWidget {
  const NexaReadableInset({
    super.key,
    required this.builder,
    this.maxWidth = NexaBreakpoints.readableContentWidth,
  });

  final Widget Function(BuildContext context, double inset) builder;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => builder(
        context,
        NexaContentWidth.insetFor(constraints.maxWidth, maxWidth: maxWidth),
      ),
    );
  }
}

/// Versão sliver do [NexaContentWidth], para `CustomScrollView`: centraliza
/// [sliver] numa coluna de até [maxWidth] pelo `padding`, sem estreitar a
/// área que rola.
class SliverNexaContentWidth extends StatelessWidget {
  const SliverNexaContentWidth({
    super.key,
    required this.sliver,
    this.maxWidth = NexaBreakpoints.readableContentWidth,
  });

  final Widget sliver;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final inset = NexaContentWidth.insetFor(
          constraints.crossAxisExtent,
          maxWidth: maxWidth,
        );
        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          sliver: sliver,
        );
      },
    );
  }
}
