import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_reading_order.dart';
import 'album_top_bar.dart';

/// Põe a [AlbumTopBar] por cima da rolagem ([child]) e troca o nome da tela
/// pelo da categoria quando o título grande some atrás dela. Rolar redesenha
/// só a barra, e só na passagem.
class AlbumTopBarHost extends StatefulWidget {
  const AlbumTopBarHost({
    super.key,
    required this.category,
    required this.deadlineLine,
    required this.onBack,
    required this.onSearch,
    required this.child,
  });

  final EnrolledAlbumCategory category;
  final String? deadlineLine;
  final VoidCallback onBack;
  final VoidCallback onSearch;

  /// A lista da tela: a rolagem vertical dela comanda a barra.
  final Widget child;

  @override
  State<AlbumTopBarHost> createState() => _AlbumTopBarHostState();
}

class _AlbumTopBarHostState extends State<AlbumTopBarHost>
    with SingleTickerProviderStateMixin {
  /// Rolagem em que o título grande já não se lê.
  static const double _titleGoneAt = 28;

  late final AnimationController _collapse = AnimationController(
    vsync: this,
    duration: AppMotion.base,
  );
  bool _isTitleGone = false;

  @override
  void dispose() {
    _collapse.dispose();
    super.dispose();
  }

  /// A de medidas chega quando o conteúdo encolhe e a lista volta sozinha, sem
  /// rolagem nenhuma.
  bool _onNotification(Notification notification) {
    final metrics = switch (notification) {
      ScrollNotification(depth: 0, :final metrics) => metrics,
      ScrollMetricsNotification(depth: 0, :final metrics) => metrics,
      _ => null,
    };
    if (metrics != null && metrics.axis == Axis.vertical) {
      _setTitleGone(metrics.pixels > _titleGoneAt);
    }
    return false;
  }

  void _setTitleGone(bool isGone) {
    if (isGone == _isTitleGone) return;
    _isTitleGone = isGone;
    final target = isGone ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _collapse.value = target;
    } else {
      _collapse.animateTo(target, curve: AppMotion.curve);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<Notification>(
          onNotification: _onNotification,
          child: AlbumReadingOrder.content(child: widget.child),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: AlbumReadingOrder.bar(
            child: AnimatedBuilder(
              animation: _collapse,
              builder: (_, _) => AlbumTopBar(
                category: widget.category,
                deadlineLine: widget.deadlineLine,
                collapse: _collapse.value,
                onBack: widget.onBack,
                onSearch: widget.onSearch,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
