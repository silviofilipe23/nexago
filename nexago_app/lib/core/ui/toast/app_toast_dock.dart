import 'package:flutter/widgets.dart';

/// Onde os avisos atracam: a distância, a partir da base da tela, do topo da
/// barra de navegação visível. `null` quando a tela não tem barra (rota
/// empilhada, modal por cima, trilho lateral do tablet) e o aviso desce para
/// a área segura.
class AppToastDock extends ChangeNotifier {
  AppToastDock();

  /// Instância do app. Testes podem criar a própria.
  static final AppToastDock instance = AppToastDock();

  final Map<Object, double> _anchors = <Object, double>{};

  double? get barTopFromBottom {
    if (_anchors.isEmpty) return null;
    return _anchors.values.reduce((a, b) => a > b ? a : b);
  }

  void report(Object anchor, double? topFromBottom) {
    final previous = _anchors[anchor];
    if (topFromBottom == null) {
      if (previous == null) return;
      _anchors.remove(anchor);
    } else {
      if (previous != null && (previous - topFromBottom).abs() < 0.5) return;
      _anchors[anchor] = topFromBottom;
    }
    notifyListeners();
  }
}

/// Embrulha a cápsula da barra de navegação e publica o topo dela no
/// [AppToastDock] enquanto a rota da barra é a de cima. Não muda o layout.
class AppToastDockAnchor extends StatefulWidget {
  const AppToastDockAnchor({
    super.key,
    required this.child,
    this.enabled = true,
    this.dock,
  });

  final Widget child;
  final AppToastDock? dock;

  /// Falso quando a barra está encoberta (um modal por cima, por exemplo).
  final bool enabled;

  @override
  State<AppToastDockAnchor> createState() => _AppToastDockAnchorState();
}

class _AppToastDockAnchorState extends State<AppToastDockAnchor> {
  bool _scheduled = false;

  AppToastDock get _dock => widget.dock ?? AppToastDock.instance;

  @override
  void dispose() {
    // Fora do build: outro aviso pode estar ouvindo o dock neste quadro.
    final dock = _dock;
    final anchor = this;
    WidgetsBinding.instance
        .addPostFrameCallback((_) => dock.report(anchor, null));
    super.dispose();
  }

  void _measureAfterFrame(bool isCurrent) {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final box = context.findRenderObject();
      if (!isCurrent || box is! RenderBox || !box.hasSize) {
        _dock.report(this, null);
        return;
      }
      final view = View.of(context);
      final screenHeight = view.physicalSize.height / view.devicePixelRatio;
      final top = box.localToGlobal(Offset.zero).dy;
      _dock.report(this, screenHeight - top);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Depende do tamanho da tela (rotação, teclado) e de a rota seguir no
    // topo: com outra página ou um modal por cima, a barra não é referência.
    MediaQuery.sizeOf(context);
    final isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    _measureAfterFrame(widget.enabled && isCurrent);
    return widget.child;
  }
}
