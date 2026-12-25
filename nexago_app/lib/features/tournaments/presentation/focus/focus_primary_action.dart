import 'package:flutter/widgets.dart';

import 'focus_section.dart';
import 'widgets/focus_glyph.dart';

/// A ação principal de uma seção: a pílula branca acima do dock.
class FocusPrimaryAction {
  const FocusPrimaryAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.semanticLabel,
    this.buttonKey = defaultButtonKey,
    this.emphasized = false,
  });

  static const Key defaultButtonKey = Key('focus-primary-action');

  final String label;
  final FocusGlyph icon;
  final VoidCallback onPressed;

  /// Para o leitor de tela, quando [label] é curto demais sozinho ("Quadra 3").
  final String? semanticLabel;
  final Key buttonKey;

  /// Pílula na largura toda e com letra maior. Só para a chamada de quadra: é
  /// a única ação do Focus que tem pressa.
  final bool emphasized;

  /// O [onPressed] fica de fora: ele é uma closure nova a cada build e, na
  /// conta, a casca redesenharia a pílula a cada ponto marcado no torneio.
  bool _looksLike(FocusPrimaryAction other) =>
      label == other.label &&
      icon == other.icon &&
      semanticLabel == other.semanticLabel &&
      buttonKey == other.buttonKey &&
      emphasized == other.emphasized;
}

/// Quem guarda a ação de cada seção. A casca cria UM e o expõe pelo
/// [FocusPrimaryActionScope]; as seções não falam com ele direto, usam o
/// [FocusPrimaryActionPublisher].
///
/// Guarda por SEÇÃO, e não só a da vez, porque o `IndexedStack` da casca mantém
/// todas montadas: a do Grupo publica a ação dela mesmo com o Agora na tela, e
/// trocar de aba já encontra a pílula certa.
class FocusPrimaryActionController extends ChangeNotifier {
  final Map<FocusSection, ({Object owner, FocusPrimaryAction action})> _slots =
      {};
  bool _disposed = false;

  FocusPrimaryAction? actionOf(FocusSection section) => _slots[section]?.action;

  void _publish(
    FocusSection section,
    Object owner,
    FocusPrimaryAction? action,
  ) {
    if (_disposed) return;
    final previous = _slots[section];
    if (action == null) {
      // Só quem publicou retira: ao trocar a chave de uma seção, a nova monta
      // antes de a antiga sair, e a antiga apagaria a ação da nova.
      if (previous == null || previous.owner != owner) return;
      _slots.remove(section);
      notifyListeners();
      return;
    }
    _slots[section] = (owner: owner, action: action);
    if (previous == null || !previous.action._looksLike(action)) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Entrega o [FocusPrimaryActionController] da casca às seções.
class FocusPrimaryActionScope extends InheritedWidget {
  const FocusPrimaryActionScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final FocusPrimaryActionController controller;

  /// Sem assinar mudanças: quem publica não pode reconstruir por causa do que
  /// publicou. `null` fora da casca (seção montada sozinha num teste).
  static FocusPrimaryActionController? maybeRead(BuildContext context) =>
      context
          .getInheritedWidgetOfExactType<FocusPrimaryActionScope>()
          ?.controller;

  @override
  bool updateShouldNotify(FocusPrimaryActionScope oldWidget) =>
      controller != oldWidget.controller;
}

/// Como uma seção do Focus põe a ação dela na pílula da casca.
///
/// Envolva o conteúdo da seção e passe a ação do estado atual:
///
/// ```dart
/// FocusPrimaryActionPublisher(
///   section: FocusSection.grupo,
///   action: court == null
///       ? null // sem ação, a pílula some e fica só o dock
///       : FocusPrimaryAction(
///           label: 'Quadra $court',
///           semanticLabel: 'Como chegar na quadra $court',
///           icon: FocusGlyph.route,
///           onPressed: () => openFocusArenaDirections(tournament),
///         ),
///   child: ListView(
///     padding: EdgeInsets.only(bottom: focusBottomClearance(context)),
///     ...
///   ),
/// )
/// ```
///
/// Regras: UM publicador por seção; a ação é declarativa (mudou o estado, passe
/// outra no próximo build); ao sair da árvore, a ação sai junto. O número da
/// quadra vem de `focusCourtShortLabelOf`. A publicação acontece depois do
/// frame, porque a pílula é desenhada fora da seção e não pode ser marcada para
/// reconstruir no meio do build dela.
class FocusPrimaryActionPublisher extends StatefulWidget {
  const FocusPrimaryActionPublisher({
    super.key,
    required this.section,
    required this.action,
    required this.child,
  });

  final FocusSection section;
  final FocusPrimaryAction? action;
  final Widget child;

  @override
  State<FocusPrimaryActionPublisher> createState() =>
      _FocusPrimaryActionPublisherState();
}

class _FocusPrimaryActionPublisherState
    extends State<FocusPrimaryActionPublisher> {
  FocusPrimaryActionController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = FocusPrimaryActionScope.maybeRead(context);
    _publish(widget.section, widget.action);
  }

  @override
  void didUpdateWidget(FocusPrimaryActionPublisher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.section != widget.section) _publish(oldWidget.section, null);
    _publish(widget.section, widget.action);
  }

  @override
  void dispose() {
    _publish(widget.section, null);
    super.dispose();
  }

  void _publish(FocusSection section, FocusPrimaryAction? action) {
    final controller = _controller;
    if (controller == null) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => controller._publish(section, this, action),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
