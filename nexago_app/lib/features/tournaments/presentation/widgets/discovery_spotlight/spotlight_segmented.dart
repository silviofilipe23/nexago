import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_segment_switcher.dart';

/// Tudo / Torneios / Ligas numa pílula de vidro, em três partes iguais que
/// ocupam a pílula inteira. O fundo da seleção desliza de uma parte até a
/// outra e o texto vira de cor conforme ele passa.
///
/// Além de tocar num item, dá para segurar a seleção e arrastá-la: o fundo
/// segue o dedo e a escolha só vale ao soltar. O aparelho vibra ao pegar e
/// ao soltar.
///
/// Quando o maior rótulo não cabe num terço (tela de 320, texto grande) as
/// partes continuam iguais, do tamanho dele, e a pílula rola na horizontal em
/// vez de cortar o texto ou empurrar os botões da barra.
class SpotlightSegmented extends StatefulWidget {
  const SpotlightSegmented({
    super.key,
    required this.selected,
    required this.onChanged,
    this.onPhoto = true,
  });

  static const double height = 48;
  static const double _thumbHeight = 40;

  /// Folga mínima entre o rótulo e a borda da parte dele. É só o piso: com
  /// espaço sobrando a parte fica mais larga. Pequena de propósito: em 375
  /// com o texto em 100% um terço tem 60 e "Torneios" ocupa 56, e rolar a
  /// pílula por causa de 2 pontos é pior que o rótulo justo.
  static const double _labelInset = 1;

  /// Quanto o fundo encolhe de cada lado enquanto o dedo o segura.
  static const double _gripInset = 2;

  /// Acima disso, em pontos por segundo, soltar é um peteleco: vale o lado
  /// para onde o dedo ia, mesmo sem ter passado da metade.
  static const double _flickVelocity = 300;

  final DiscoveryListSegment selected;
  final ValueChanged<DiscoveryListSegment> onChanged;
  final bool onPhoto;

  @override
  State<SpotlightSegmented> createState() => _SpotlightSegmentedState();
}

class _SpotlightSegmentedState extends State<SpotlightSegmented>
    with TickerProviderStateMixin {
  static const _thumbKey = ValueKey('spotlight-segmented-thumb');
  static const _segments = DiscoveryListSegment.values;

  /// Só para trazer o item escolhido à vista quando a pílula rola.
  final _segmentKeys = [for (final _ in _segments) GlobalKey()];

  /// Onde o fundo está, em índice de item: 1,5 é a meio caminho entre o
  /// segundo e o terceiro.
  late final AnimationController _position;

  /// 1 enquanto o dedo segura a seleção.
  late final AnimationController _grip;

  /// Tudo que muda o lugar ou o tamanho do fundo.
  late final Listenable _thumbMotion;

  @override
  void initState() {
    super.initState();
    _position = AnimationController(
      vsync: this,
      upperBound: (_segments.length - 1).toDouble(),
      value: widget.selected.index.toDouble(),
    );
    _grip = AnimationController(vsync: this, duration: AppMotion.fast);
    _thumbMotion = Listenable.merge([_position, _grip]);
  }

  @override
  void didUpdateWidget(covariant SpotlightSegmented oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    _slideTo(widget.selected.index);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealSelected());
  }

  @override
  void dispose() {
    _position.dispose();
    _grip.dispose();
    super.dispose();
  }

  void _slideTo(int index) {
    final target = index.toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _position.value = target;
      return;
    }
    // No mesmo tempo do conteúdo da tela: os dois chegam juntos.
    _position.animateTo(
      target,
      duration: SpotlightSegmentSwitcher.duration,
      curve: AppMotion.curve,
    );
  }

  // ── Segurar e arrastar ──────────────────────────────────────────────────

  void _setGrip({required bool held}) {
    final target = held ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _grip.value = target;
    } else {
      _grip.animateTo(target);
    }
  }

  void _onDragDown(DragDownDetails details) {
    _setGrip(held: true);
    unawaited(HapticFeedback.lightImpact());
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final itemWidth = _segmentKeys.first.currentContext?.size?.width;
    if (itemWidth == null || itemWidth <= 0) return;
    // O controlador não deixa passar das pontas.
    _position.value += details.delta.dx / itemWidth;
  }

  void _onDragEnd(DragEndDetails details) {
    _setGrip(held: false);
    // Mais firme que o de pegar: é o fundo assentando no lugar.
    unawaited(HapticFeedback.mediumImpact());
    final velocity = details.velocity.pixelsPerSecond.dx;
    final value = _position.value;
    final index = switch (velocity) {
      > SpotlightSegmented._flickVelocity => value.ceil(),
      < -SpotlightSegmented._flickVelocity => value.floor(),
      _ => value.round(),
    };
    _slideTo(index);
    final segment = _segments[index];
    if (segment != widget.selected) widget.onChanged(segment);
  }

  /// Também chega aqui o toque simples na seleção, que solta sem arrastar:
  /// nada assentou, então a vibração é a mesma leve de pegar.
  void _onDragCancel() {
    _setGrip(held: false);
    unawaited(HapticFeedback.lightImpact());
    _slideTo(widget.selected.index);
  }

  static String _label(DiscoveryListSegment segment) => switch (segment) {
        DiscoveryListSegment.all => 'Tudo',
        DiscoveryListSegment.tournaments => 'Torneios',
        DiscoveryListSegment.leagues => 'Ligas',
      };

  void _revealSelected() {
    if (!mounted) return;
    final target = _segmentKeys[widget.selected.index].currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.5,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.base,
      curve: AppMotion.curve,
    );
  }

  /// Fundo da seleção dentro de [area]: um terço dela, na posição do item,
  /// um pouco menor enquanto o dedo o segura. O fundo e a tinta dos rótulos
  /// saem daqui, para a cor do texto virar exatamente na borda dele.
  Rect _thumbRect(Size area) {
    const height = SpotlightSegmented._thumbHeight;
    final width = area.width / _segments.length;
    return Rect.fromLTWH(
      width * _position.value,
      (area.height - height) / 2,
      width,
      height,
    ).deflate(SpotlightSegmented._gripInset * _grip.value);
  }

  /// Tinta dos rótulos: a de selecionado só na faixa que o fundo cobre. O
  /// corte é reto; na altura do texto a ponta redonda do fundo desvia menos
  /// de um ponto.
  Shader _inkShader(
    Rect bounds, {
    required Color idle,
    required Color selected,
  }) {
    if (bounds.width <= 0) {
      return LinearGradient(colors: [idle, idle]).createShader(bounds);
    }
    final thumb = _thumbRect(bounds.size);
    final start = (thumb.left / bounds.width).clamp(0.0, 1.0);
    final end = (thumb.right / bounds.width).clamp(start, 1.0);
    return LinearGradient(
      colors: [idle, idle, selected, selected, idle, idle],
      stops: [0, start, start, end, end, 1],
    ).createShader(bounds);
  }

  /// Só a seleção se deixa arrastar. O gesto nasce dentro da área que rola
  /// e por isso ganha dela: arrastar em cima da seleção move o fundo, e em
  /// qualquer outro ponto continua rolando a pílula quando ela não cabe.
  Widget _draggableWhenSelected({
    required bool selected,
    required Widget child,
  }) {
    return GestureDetector(
      onHorizontalDragDown: selected ? _onDragDown : null,
      onHorizontalDragStart: selected ? (_) => _position.stop() : null,
      onHorizontalDragUpdate: selected ? _onDragUpdate : null,
      onHorizontalDragEnd: selected ? _onDragEnd : null,
      onHorizontalDragCancel: selected ? _onDragCancel : null,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final onPhoto = widget.onPhoto;
    final thumbFill = onPhoto ? AppColors.onSurface : colors.onSurface;
    final selectedInk = onPhoto ? AppColors.canvas : colors.canvas;
    final idleInk = onPhoto ? AppColors.white : colors.onSurface;

    final labels = Row(
      children: [
        for (final segment in _segments)
          Expanded(
            child: _draggableWhenSelected(
              selected: segment == widget.selected,
              child: _Segment(
                key: _segmentKeys[segment.index],
                label: _label(segment),
                selected: segment == widget.selected,
                onTap: () => widget.onChanged(segment),
              ),
            ),
          ),
      ],
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'O que mostrar',
      child: ClipRRect(
        borderRadius: AppRadii.pillAll,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: SpotlightSegmented.height,
            foregroundDecoration: BoxDecoration(
              borderRadius: AppRadii.pillAll,
              border: Border.all(
                color: onPhoto
                    ? AppColors.white.withValues(alpha: 0.16)
                    : colors.outline.withValues(alpha: 0.5),
              ),
            ),
            color: onPhoto
                ? AppColors.black.withValues(alpha: 0.42)
                : colors.surfaceRaised,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                // Terços iguais: a largura da pílula quando cabe, senão três
                // vezes o maior rótulo.
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: IntrinsicWidth(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      // Os rótulos dão o tamanho; o fundo ocupa a mesma área,
                      // por baixo, e rola junto com eles.
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              key: _thumbKey,
                              painter: _ThumbPainter(
                                rectFor: _thumbRect,
                                color: thumbFill,
                                repaint: _thumbMotion,
                              ),
                            ),
                          ),
                          AnimatedBuilder(
                            animation: _thumbMotion,
                            // Função nova a cada quadro: é o que faz a
                            // máscara repintar com o fundo no lugar novo.
                            builder: (context, child) => ShaderMask(
                              blendMode: BlendMode.srcIn,
                              shaderCallback: (bounds) => _inkShader(
                                bounds,
                                idle: idleInk,
                                selected: selectedInk,
                              ),
                              child: child,
                            ),
                            child: labels,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter({
    required this.rectFor,
    required this.color,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final Rect Function(Size area) rectFor;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = rectFor(size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ThumbPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.rectFor != rectFor;
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: SpotlightSegmented.height,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SpotlightSegmented._labelInset,
              ),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                // A cor vem da máscara em volta dos rótulos; aqui só importa
                // ser opaca.
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
