import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/messages.dart';
import 'roda_style.dart';

/// Uma conversa na roda.
class RodaWheelEntry {
  const RodaWheelEntry({
    required this.conversation,
    required this.name,
    required this.shortName,
    required this.role,
    required this.semanticLabel,
    this.unread = 0,
    this.pending = false,
  });

  final Conversation conversation;
  final String name;

  /// Embaixo dos vizinhos.
  final String shortName;

  /// Embaixo do nome de quem está no centro.
  final String role;
  final String semanticLabel;
  final int unread;

  /// Remarcação esperando resposta.
  final bool pending;

  String get id => conversation.id;
}

/// Lugar de um avatar a [d] passos do centro: tamanho, desvio e queda.
({double scale, double x, double y}) _place(double d) {
  double curve(List<double> pts) {
    final a = math.min(2.999, d.abs());
    final i = a.floor();
    return pts[i] + (pts[i + 1] - pts[i]) * (a - i);
  }

  return (
    scale: curve(const [1, 0.72, 0.5, 0.36]),
    x: d.sign * curve(const [0, 111, 187, 244]),
    y: curve(const [0, 7, 22, 44]),
  );
}

const double _disc = 104;
const double _discTop = 13;

/// Em tela estreita a roda inteira encolhe junto.
double _fit(double width) => (width / 360).clamp(0.8, 1.0);

/// Tela baixa para o tamanho da letra: a roda encolhe para sobrar lista.
bool _isCompact(BuildContext context) =>
    MediaQuery.sizeOf(context).height / (_scalerOf(context).scale(14) / 14) <
    640;

TextScaler _scalerOf(BuildContext context) => MediaQuery.textScalerOf(context)
    .clamp(maxScaleFactor: RodaWheel._maxTextScale);

/// Quanto o disco encolhe na roda compacta (104 → 64). O vizinho fica com
/// 46, ainda acima do alvo de toque.
const double _compactDisc = 0.62;

/// A roda de conversas: o avatar do centro cresce e mostra nome e papel; os
/// vizinhos encolhem e descem pela curva. Gira com o dedo, com inércia, e
/// encaixa na conversa mais próxima. Tocar em qualquer avatar abre a
/// conversa dele.
class RodaWheel extends StatefulWidget {
  const RodaWheel({
    super.key,
    required this.entries,
    required this.viewerUid,
    required this.onOpen,
  });

  /// Na ordem da caixa.
  final List<RodaWheelEntry> entries;
  final String viewerUid;
  final ValueChanged<Conversation> onOpen;

  static double heightOf(BuildContext context) {
    final scaler = _scalerOf(context);
    if (_isCompact(context)) {
      return _compactCaptionTop + scaler.scale(17) * 22 / 17 + 2;
    }
    return _captionTop(scaler) +
        scaler.scale(21) * 27 / 21 +
        scaler.scale(13) * 18 / 13 +
        8;
  }

  static const double _maxTextScale = 1.4;

  /// Compacta: só o nome de quem está no centro, logo abaixo do disco.
  static const double _compactCaptionTop = 80;

  static double _captionTop(TextScaler scaler) =>
      139 + math.max(0, scaler.scale(12.5) * 16 / 12.5 - 16);

  @override
  State<RodaWheel> createState() => RodaWheelState();
}

class RodaWheelState extends State<RodaWheel>
    with SingleTickerProviderStateMixin {
  /// Posição contínua: inteiro = uma conversa no centro.
  late final _pos = AnimationController.unbounded(vsync: this);
  bool _turning = false;

  int get _count => widget.entries.length;

  /// Com um ou dois não há volta: a roda tem começo e fim.
  bool get _loops => _count > 2;

  int get centered => _count == 0 ? 0 : _wrap(_pos.value.round());

  int _wrap(int i) => _loops ? i % _count : i.clamp(0, _count - 1);

  @override
  void didUpdateWidget(RodaWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (_turning || _count == 0) return;
    // A lista mudou de ordem: quem estava no centro (fora do começo)
    // continua no centro.
    final was = old.entries.isEmpty
        ? 0
        : _pos.value.round() % old.entries.length;
    if (was < old.entries.length &&
        was < _count &&
        widget.entries[was].id == old.entries[was].id) {
      return;
    }
    final now = was == 0
        ? 0
        : widget.entries.indexWhere((e) => e.id == old.entries[was].id);
    _pos.value = math.max(0, now).toDouble();
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _settle(double velocity) {
    var target = (_pos.value + velocity * 0.16).roundToDouble();
    if (!_loops) target = target.clamp(0, _count - 1).toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pos.value = target;
      _snapped();
      return;
    }
    _pos
        .animateWith(
          SpringSimulation(
            const SpringDescription(mass: 1, stiffness: 150, damping: 19),
            _pos.value,
            target,
            velocity,
            tolerance: const Tolerance(distance: 0.01, velocity: 0.1),
          ),
        )
        .then<void>((_) {
      if (mounted) _snapped();
    });
  }

  /// Encaixou: a posição volta para dentro da primeira volta.
  void _snapped() {
    HapticFeedback.selectionClick();
    _pos.value = _wrap(_pos.value.round()).toDouble();
  }

  /// Uma volta completa (puxar para atualizar).
  Future<void> turn() async {
    if (_turning || _count == 0 || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _turning = true;
    final from = _pos.value.roundToDouble();
    try {
      if (_loops) {
        await _pos
            .animateTo(
              from + _count,
              duration: const Duration(milliseconds: 1500),
              curve: Curves.easeInOutCubic,
            )
            .orCancel;
        if (mounted) _pos.value = _wrap(from.round()).toDouble();
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
    } on TickerCanceled {
      // A tela saiu no meio da volta.
    } finally {
      _turning = false;
    }
  }

  void _drag(DragUpdateDetails d, double step) {
    if (_turning) return;
    var next = _pos.value - d.delta.dx / step;
    if (!_loops) next = next.clamp(-0.35, _count - 1 + 0.35);
    _pos.value = next;
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: RodaWheel._maxTextScale,
      child: LayoutBuilder(
        builder: (context, box) {
          final k = _fit(box.maxWidth);
          final step = 104 * k;
          final scaler = MediaQuery.textScalerOf(context);
          final compact = _isCompact(context);
          final wheel = AnimatedBuilder(
            animation: _pos,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                ..._items(context, box.maxWidth, k, compact),
                _caption(
                  context,
                  compact
                      ? RodaWheel._compactCaptionTop
                      : RodaWheel._captionTop(scaler),
                  compact,
                ),
              ],
            ),
          );
          return Semantics(
            container: true,
            explicitChildNodes: true,
            label: 'Roda de conversas',
            child: SizedBox(
              height: RodaWheel.heightOf(context),
              width: double.infinity,
              child: _count < 2
                  ? wheel
                  : GestureDetector(
                      key: const Key('roda-gesture'),
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (_) {
                        if (!_turning) _pos.stop();
                      },
                      onHorizontalDragUpdate: (d) => _drag(d, step),
                      onHorizontalDragEnd: (d) {
                        if (!_turning) {
                          _settle(-d.velocity.pixelsPerSecond.dx / step);
                        }
                      },
                      child: wheel,
                    ),
            ),
          );
        },
      ),
    );
  }

  double _distance(int i) {
    if (!_loops) return i - _pos.value;
    final n = _count;
    final turns = (i - _pos.value + n / 2) % n;
    return turns - n / 2;
  }

  List<Widget> _items(
    BuildContext context,
    double width,
    double k,
    bool compact,
  ) {
    // Some antes de trocar de lado, do outro lado da roda.
    final edge = _loops ? math.min(2.8, _count / 2) : 2.8;
    final visible = [
      for (var i = 0; i < _count; i++)
        if (_distance(i) case final d when d.abs() < edge)
          (entry: widget.entries[i], d: d),
    ]..sort((a, b) => b.d.abs().compareTo(a.d.abs()));
    return [
      for (final v in visible) ...[
        _avatar(
          context,
          v.entry,
          _place(v.d),
          width / 2,
          k,
          compact: compact,
          opacity: ((edge - v.d.abs()) * 2).clamp(0.0, 1.0),
        ),
        if (!compact) _label(context, v.entry, v.d, width / 2, k),
      ],
    ];
  }

  Widget _avatar(
    BuildContext context,
    RodaWheelEntry e,
    ({double scale, double x, double y}) place,
    double center,
    double k, {
    required bool compact,
    required double opacity,
  }) {
    final colors = context.themeColors;
    final canvas = colors.canvas;
    // Os selos encolhem menos que o disco para seguirem legíveis.
    final shrink = compact ? _compactDisc : 1.0;
    final keep = compact
        ? 0.8 / (place.scale * shrink)
        : math.min(1.7, 1 / place.scale);
    // Na compacta eles crescem para fora, sem cobrir as iniciais.
    final anchor = compact ? -0.6 : 0.4;
    final radius = e.conversation.isGroup ? _disc * 0.32 : _disc / 2;
    BoxDecoration ring(double grow, Color color) => BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius + grow),
        );
    return Positioned(
      key: ValueKey('roda-place-${e.id}'),
      left: center + place.x * k - _disc / 2,
      // O centro do disco sobe junto com o tamanho.
      top: (_discTop + _disc / 2 + place.y) * shrink - _disc / 2,
      width: _disc,
      height: _disc,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: place.scale * (compact ? _compactDisc : k),
          child: Semantics(
            button: true,
            label: e.semanticLabel,
            excludeSemantics: true,
            onTap: () => widget.onOpen(e.conversation),
            child: _RodaTap(
              key: Key('roda-${e.id}'),
              onTap: () => widget.onOpen(e.conversation),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (e.unread > 0) ...[
                    Positioned.fill(
                      left: -8,
                      top: -8,
                      right: -8,
                      bottom: -8,
                      child: DecoratedBox(
                        key: Key('roda-ring-${e.id}'),
                        decoration: ring(8, AppColors.brand),
                      ),
                    ),
                    Positioned.fill(
                      left: -4,
                      top: -4,
                      right: -4,
                      bottom: -4,
                      child: DecoratedBox(decoration: ring(4, canvas)),
                    ),
                  ],
                  RodaAvatar.of(
                    context,
                    e.conversation,
                    widget.viewerUid,
                    size: _disc,
                    opaqueOver: canvas,
                  ),
                  if (e.unread > 0)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Transform.scale(
                        scale: keep,
                        alignment: Alignment(anchor, -anchor),
                        child: _halo(
                          canvas,
                          RodaUnreadBadge(
                            key: Key('roda-unread-${e.id}'),
                            count: e.unread,
                            size: 28,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  if (e.pending)
                    Positioned(
                      right: -4,
                      bottom: -2,
                      child: Transform.scale(
                        scale: keep,
                        alignment: Alignment(anchor, anchor),
                        child: _halo(
                          canvas,
                          Container(
                            key: Key('roda-pending-${e.id}'),
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: AppColors.pending,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.schedule_rounded,
                              size: 21,
                              color: ProfessorLinksStyle.onBrand,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Respiro da cor do fundo em volta do selo.
  Widget _halo(Color canvas, Widget child) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: canvas, spreadRadius: 4)],
        ),
        child: child,
      );

  Widget _label(
    BuildContext context,
    RodaWheelEntry e,
    double d,
    double center,
    double k,
  ) {
    final place = _place(d), a = d.abs();
    final opacity =
        ((a - 0.6) * 2.5).clamp(0.0, 1.0) * ((1.6 - a) * 2.5).clamp(0.0, 1.0);
    final width = 104 * k;
    return Positioned(
      key: ValueKey('roda-label-${e.id}'),
      left: center + place.x * 1.02 * k - width / 2,
      top: place.y + _discTop + _disc / 2 + 52 * place.scale * k + 11,
      width: width,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Opacity(
            opacity: opacity,
            child: Text(
              e.shortName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: rodaSora(
                12.5,
                16,
                FontWeight.w600,
                context.themeColors.rodaSoft,
                spacing: 0,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _caption(BuildContext context, double top, bool compact) {
    final colors = context.themeColors;
    final off = (_pos.value - _pos.value.round()).abs();
    final e = widget.entries[centered];
    return Positioned(
      left: 24,
      right: 24,
      top: top,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Opacity(
            opacity: (1 - off * 2.6).clamp(0.0, 1.0),
            child: Column(
              key: const Key('roda-caption'),
              children: [
                Text(
                  e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: compact
                      ? rodaSora(17, 22, FontWeight.w800, colors.onSurface,
                          spacing: -0.5)
                      : rodaSora(21, 27, FontWeight.w800, colors.onSurface,
                          spacing: -0.7),
                ),
                if (!compact)
                  Text(
                    e.role,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: rodaSora(
                        13, 18, FontWeight.w600, colors.onSurfaceMuted,
                        spacing: 0),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Toque no avatar: encolhe enquanto o dedo está em cima.
class _RodaTap extends StatefulWidget {
  const _RodaTap({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_RodaTap> createState() => _RodaTapState();
}

class _RodaTapState extends State<_RodaTap> {
  bool _down = false;

  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        child: AnimatedScale(
          scale: _down ? 0.93 : 1,
          duration: RodaMotion.of(context, 160),
          curve: RodaMotion.ease,
          child: widget.child,
        ),
      );
}

/// A roda sem ninguém: discos vazios no lugar dos avatares. Serve ao vazio,
/// ao carregando e ao erro.
class RodaGhostWheel extends StatelessWidget {
  const RodaGhostWheel({super.key, this.icon});

  /// No disco do centro.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final k = _fit(box.maxWidth);
          return SizedBox(
            height: 176,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final d in const [-2, 2, -1, 1, 0])
                  if (_place(d.toDouble()) case final p)
                    Positioned(
                      left: box.maxWidth / 2 + p.x * k - _disc / 2,
                      top: _discTop + p.y,
                      width: _disc,
                      height: _disc,
                      child: Transform.scale(
                        scale: p.scale * k,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.surfaceRaised
                                .withValues(alpha: 1 - d.abs() * 0.25),
                          ),
                          child: d == 0 && icon != null
                              ? Icon(
                                  icon,
                                  size: 40,
                                  color: colors.onSurfaceMuted,
                                )
                              : null,
                        ),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}
