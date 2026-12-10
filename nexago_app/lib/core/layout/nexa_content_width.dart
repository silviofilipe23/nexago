import 'package:flutter/widgets.dart';

import 'nexa_breakpoints.dart';

/// Limita a largura do conteúdo e o centraliza na horizontal.
///
/// No celular não muda nada (a tela é mais estreita que [maxWidth]); no
/// tablet impede que formulário, lista e texto estiquem de borda a borda.
/// Fundo e cabeçalhos com arte devem ficar FORA dele, ocupando a largura toda.
class NexaContentWidth extends StatelessWidget {
  const NexaContentWidth({
    super.key,
    required this.child,
    this.maxWidth = NexaBreakpoints.readableContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
