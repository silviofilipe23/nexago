import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_segment_switcher.dart';

/// Tudo / Torneios / Ligas numa pílula de vidro. O fundo da seleção desliza
/// de um rótulo até o outro e o texto vira de cor conforme ele passa.
///
/// Quando os rótulos não cabem (tela de 320, texto grande) a pílula rola na
/// horizontal em vez de cortar o texto ou empurrar os botões da barra.
class SpotlightSegmented extends StatefulWidget {
  const SpotlightSegmented({
    super.key,
    required this.selected,
    required this.onChanged,
    this.onPhoto = true,
  });

  static const double height = 48;

  final DiscoveryListSegment selected;
  final ValueChanged<DiscoveryListSegment> onChanged;
  final bool onPhoto;

  @override
  State<SpotlightSegmented> createState() => _SpotlightSegmentedState();
}

class _SpotlightSegmentedState extends State<SpotlightSegmented>
    with SingleTickerProviderStateMixin {
  static const _thumbKey = ValueKey('spotlight-segmented-thumb');
  static const _segments = DiscoveryListSegment.values;

  /// Na ordem dos rótulos, como a posição do fundo.
  final _pillKeys = [for (final _ in _segments) GlobalKey()];

  /// Onde o fundo está, em índice de rótulo: 1,5 é a meio caminho entre o
  /// segundo e o terceiro.
  late final AnimationController _position;
  late final _ThumbGeometry _thumb;

  @override
  void initState() {
    super.initState();
    _position = AnimationController(
      vsync: this,
      upperBound: (_segments.length - 1).toDouble(),
      value: widget.selected.index.toDouble(),
    );
    _thumb = _ThumbGeometry(
      position: _position,
      track: GlobalKey(),
      pills: _pillKeys,
    );
  }

  @override
  void didUpdateWidget(covariant SpotlightSegmented oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    final target = widget.selected.index.toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _position.value = target;
    } else {
      // No mesmo tempo do conteúdo da tela: os dois chegam juntos.
      _position.animateTo(
        target,
        duration: SpotlightSegmentSwitcher.duration,
        curve: AppMotion.curve,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealSelected());
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  static String _label(DiscoveryListSegment segment) => switch (segment) {
        DiscoveryListSegment.all => 'Tudo',
        DiscoveryListSegment.tournaments => 'Torneios',
        DiscoveryListSegment.leagues => 'Ligas',
      };

  void _revealSelected() {
    if (!mounted) return;
    final target = _pillKeys[widget.selected.index].currentContext;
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

  /// Tinta dos rótulos: a de selecionado só na faixa que o fundo cobre. O
  /// corte é reto; na altura do texto a ponta redonda do fundo desvia menos
  /// de um ponto.
  Shader _inkShader(
    Rect bounds, {
    required Color idle,
    required Color selected,
  }) {
    final thumb = _thumb.rect;
    if (thumb == null || bounds.width <= 0) {
      return LinearGradient(colors: [idle, idle]).createShader(bounds);
    }
    final start = (thumb.left / bounds.width).clamp(0.0, 1.0);
    final end = (thumb.right / bounds.width).clamp(start, 1.0);
    return LinearGradient(
      colors: [idle, idle, selected, selected, idle, idle],
      stops: [0, start, start, end, end, 1],
    ).createShader(bounds);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final onPhoto = widget.onPhoto;
    final thumbFill = onPhoto ? AppColors.onSurface : colors.onSurface;
    final selectedInk = onPhoto ? AppColors.canvas : colors.canvas;
    final idleInk = onPhoto ? AppColors.white : colors.onSurface;

    final labels = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final segment in _segments)
          _Segment(
            pillKey: _pillKeys[segment.index],
            label: _label(segment),
            selected: segment == widget.selected,
            onTap: () => widget.onChanged(segment),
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
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    // Os rótulos dão o tamanho; o fundo ocupa a mesma área,
                    // por baixo, e rola junto com eles.
                    child: Stack(
                      key: _thumb.track,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            key: _thumbKey,
                            painter: _ThumbPainter(
                              thumb: _thumb,
                              color: thumbFill,
                            ),
                          ),
                        ),
                        AnimatedBuilder(
                          animation: _position,
                          // Função nova a cada quadro: é o que faz a máscara
                          // repintar com o fundo no lugar novo.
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
    );
  }
}

/// Onde o fundo da seleção está agora.
///
/// Os rótulos têm larguras diferentes, então o lugar sai da caixa de cada um,
/// lida na hora de pintar: o layout já acabou e nada fica um quadro atrasado
/// quando a pílula muda de tamanho.
class _ThumbGeometry {
  const _ThumbGeometry({
    required this.position,
    required this.track,
    required this.pills,
  });

  final Animation<double> position;

  /// Área que rola, onde o fundo é pintado.
  final GlobalKey track;
  final List<GlobalKey> pills;

  /// Nas coordenadas de [track]. Nulo antes do primeiro layout.
  Rect? get rect {
    final value = position.value.clamp(0, pills.length - 1).toDouble();
    final from = value.floor();
    return Rect.lerp(_pillRect(from), _pillRect(value.ceil()), value - from);
  }

  Rect? _pillRect(int index) {
    final area = track.currentContext?.findRenderObject();
    final pill = pills[index].currentContext?.findRenderObject();
    if (area is! RenderBox || pill is! RenderBox || !pill.hasSize) return null;
    return pill.localToGlobal(Offset.zero, ancestor: area) & pill.size;
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter({required this.thumb, required this.color})
      : super(repaint: thumb.position);

  final _ThumbGeometry thumb;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = thumb.rect;
    if (rect == null) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ThumbPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.thumb != thumb;
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.pillKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// Marca a caixa que o fundo da seleção ocupa quando chega aqui.
  final GlobalKey pillKey;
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
            child: Container(
              key: pillKey,
              height: 40,
              constraints: const BoxConstraints(minWidth: 48),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              alignment: Alignment.center,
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
