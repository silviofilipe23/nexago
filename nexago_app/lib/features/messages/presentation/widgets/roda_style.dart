import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/inbox_sections.dart';
import '../../domain/messages.dart';

/// Superfícies das Mensagens do atleta. No escuro são as do desenho; no
/// claro, o bloco é branco sobre o canvas e os controles usam as elevadas.
extension RodaPalette on AppThemeColors {
  /// Bloco da lista, cartão e trilho do segmentado.
  Color get rodaBlock => isDark ? surfaceRaised : surfaceCard;
  Color get rodaTrack => surfaceRaised;

  /// Voltar, doca e avisos.
  Color get rodaControl => isDark ? surfaceSheet : surfaceRaised;
  Color get rodaDock => isDark ? surfaceSheet : surfaceCard;
  Color get rodaSheet => isDark ? surfaceSheet : surfaceCard;

  /// Botão secundário e polegar do segmentado.
  Color get rodaButton => isDark ? const Color(0xFF303036) : surfaceSheet;
  Color get rodaThumb => isDark ? const Color(0xFF303036) : surfaceCard;
  Color get rodaBubble => isDark ? const Color(0xFF1F1F24) : surfaceRaised;

  /// Enviar apagado e selo neutro.
  Color get rodaIdle => isDark ? const Color(0xFF26262A) : surfaceRaised;

  /// Texto secundário sobre as superfícies elevadas.
  Color get rodaSoft => onSurface.withValues(alpha: isDark ? 0.74 : 0.76);

  /// Contorno que separa o branco do canvas claro; some no escuro.
  Color get rodaHairline =>
      isDark ? Colors.transparent : onSurface.withValues(alpha: 0.08);

  List<BoxShadow> get rodaLift => isDark
      ? const []
      : [
          BoxShadow(
            color: onSurface.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ];
}

abstract final class RodaMotion {
  /// Assenta sem passar do ponto.
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);

  /// Passa um pouco do ponto e volta.
  static const Curve spring = Cubic(0.24, 1.22, 0.36, 1);

  static Duration of(BuildContext context, int ms) =>
      MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: ms);
}

abstract final class RodaMetrics {
  /// Folga entre a safe area e o botão de voltar.
  static const double topGap = 7;
  static const double back = 46;
  static const double dock = 60;

  /// Coluna da doca e do compositor no tablet.
  static const double maxDockWidth = 560;

  /// Altura da doca acima da borda: a safe area ou, com o teclado aberto,
  /// uma folga curta. Em foco ela sobe um pouco.
  static double dockBottom(
    BuildContext context, {
    required bool keyboard,
    double focus = 0,
  }) =>
      keyboard
          ? 12
          : math.max(MediaQuery.paddingOf(context).bottom, 16) + 12 * focus;
}

TextStyle rodaSora(
  double size,
  double line,
  FontWeight weight,
  Color color, {
  double spacing = -0.2,
}) =>
    AppTypography.soraRegular(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: line / size,
      color: color,
    );

TextStyle rodaMono(
  double size,
  double line,
  FontWeight weight,
  Color color, {
  double spacing = -0.3,
}) =>
    AppTypography.mono(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: line / size,
      color: color,
    );

/// Toque com a resposta do desenho: encolhe um pouco enquanto o dedo está
/// em cima. O rótulo do leitor de tela fica com quem usa.
class RodaPressable extends StatefulWidget {
  const RodaPressable({
    super.key,
    required this.onTap,
    required this.child,
    this.color = Colors.transparent,
    this.pressedColor,
    this.shape = const StadiumBorder(),
    this.pressedScale = 0.94,
  });

  final VoidCallback? onTap;
  final Widget child;
  final Color color;
  final Color? pressedColor;
  final ShapeBorder shape;
  final double pressedScale;

  @override
  State<RodaPressable> createState() => _RodaPressableState();
}

class _RodaPressableState extends State<RodaPressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: _down ? widget.pressedScale : 1,
        duration: RodaMotion.of(context, 160),
        curve: RodaMotion.ease,
        child: Material(
          color: widget.color,
          shape: widget.shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            customBorder: widget.shape,
            splashFactory: NoSplash.splashFactory,
            highlightColor: widget.pressedColor ??
                context.themeColors.onSurface.withValues(alpha: 0.05),
            onHighlightChanged: (v) => setState(() => _down = v),
            child: widget.child,
          ),
        ),
      );
}

/// Botão redondo (voltar).
class RodaRoundButton extends StatelessWidget {
  const RodaRoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      label: label,
      child: RodaPressable(
        color: colors.rodaControl,
        shape: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: RodaMetrics.back,
          child: Icon(icon, size: 24, color: colors.onSurface),
        ),
      ),
    );
  }
}

/// Botão em pílula, secundário por padrão ou no laranja da marca.
class RodaPillButton extends StatelessWidget {
  const RodaPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.quiet = false,
    this.loading = false,
    this.height = 46,
    this.fontSize = 14,
    this.padding = 17,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;

  /// Sem fundo ("Recusar").
  final bool quiet;
  final bool loading;
  final double height;
  final double fontSize;
  final double padding;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = primary
        ? ProfessorLinksStyle.onBrand
        : quiet
            ? colors.rodaSoft
            : colors.onSurface;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: RodaPressable(
        color: primary
            ? AppColors.brand
            : quiet
                ? Colors.transparent
                : colors.rodaButton,
        pressedColor: primary ? AppColors.brandPressed : null,
        onTap: onTap,
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: padding),
          child: Center(
            widthFactor: 1,
            child: loading
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: ink),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: rodaSora(
                      fontSize,
                      fontSize + 5,
                      primary ? FontWeight.w800 : FontWeight.w700,
                      ink,
                      spacing: -0.3,
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
  }
}

/// Mostra e esconde [child] recolhendo a altura. Escondido, sai da árvore
/// (a menos que [keepAlive] peça para guardar o estado dele).
class RodaReveal extends StatefulWidget {
  const RodaReveal({
    super.key,
    required this.visible,
    required this.child,
    this.keepAlive = false,
  });

  final bool visible;
  final bool keepAlive;
  final Widget child;

  @override
  State<RodaReveal> createState() => _RodaRevealState();
}

class _RodaRevealState extends State<RodaReveal>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    value: widget.visible ? 1 : 0,
  );
  late final _size = CurvedAnimation(
    parent: _controller,
    curve: RodaMotion.ease,
    reverseCurve: RodaMotion.ease.flipped,
  );

  @override
  void didUpdateWidget(RodaReveal old) {
    super.didUpdateWidget(old);
    if (old.visible == widget.visible) return;
    _controller.duration = RodaMotion.of(context, 420);
    widget.visible ? _controller.forward() : _controller.reverse();
  }

  @override
  void dispose() {
    _size.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          if (_controller.isDismissed && !widget.keepAlive) {
            return const SizedBox(width: double.infinity);
          }
          return IgnorePointer(
            ignoring: !widget.visible,
            child: ExcludeSemantics(
              excluding: !widget.visible,
              child: ClipRect(
                clipper: _controller.isCompleted ? const _NoClip() : null,
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: _size.value,
                  child: Opacity(opacity: _controller.value, child: child),
                ),
              ),
            ),
          );
        },
      );
}

/// Parado, nada é cortado (o anel e o toque passam da borda).
class _NoClip extends CustomClipper<Rect> {
  const _NoClip();

  @override
  Rect getClip(Size size) => Rect.largest;

  @override
  bool shouldReclip(_NoClip oldClipper) => false;
}

// ── avatar ───────────────────────────────────────────────────────────────

/// Tom do disco pelo tipo de conversa; pessoas e turmas alternam entre dois
/// tons, sempre o mesmo para a mesma conversa.
Color conversationTone(Conversation c, AppThemeColors colors) {
  if (c.closed) return colors.onSurfaceMuted;
  return switch (c.kind) {
    ConversationKind.classGroup => _odd(c.id) ? colors.pending : colors.win,
    ConversationKind.centerDesk =>
      colors.isDark ? AppColors.brandHover : colors.brandText,
    ConversationKind.arena || ConversationKind.arenaStudent => colors.invite,
    _ => professorTone(c.professorUid, colors),
  };
}

/// O mesmo professor tem o mesmo tom na caixa e na folha "Nova mensagem".
Color professorTone(String uid, AppThemeColors colors) =>
    _odd(uid) ? colors.squad : colors.invite;

bool _odd(String id) => id.codeUnits.fold(0, (s, u) => s + u).isOdd;

/// Marca do lugar no disco: sol sobre a areia (centro) ou ondas (arena).
enum RodaPlaceMark { sun, waves }

class RodaAvatar extends StatelessWidget {
  const RodaAvatar({
    super.key,
    required this.initials,
    required this.tone,
    required this.size,
    this.photoUrl,
    this.square = false,
    this.mark,
    this.opaqueOver,
  });

  /// O avatar da conversa como [viewerUid] a vê.
  factory RodaAvatar.of(
    BuildContext context,
    Conversation c,
    String viewerUid, {
    Key? key,
    required double size,
    Color? opaqueOver,
  }) {
    final arenaSide = c.isArena && !c.viewedByArenaStaff(viewerUid) ||
        c.isArenaStudent && viewerUid != c.professorUid;
    final desk = c.isCenterDesk && !c.centerStaffSide(viewerUid);
    return RodaAvatar(
      key: key,
      initials: conversationInitials(conversationNameParts(c, viewerUid).name),
      photoUrl: arenaSide ? null : c.photoFor(viewerUid),
      tone: conversationTone(c, context.themeColors),
      size: size,
      square: c.isGroup,
      mark: arenaSide
          ? RodaPlaceMark.waves
          : desk
              ? RodaPlaceMark.sun
              : null,
      opaqueOver: opaqueOver,
    );
  }

  final String initials;
  final String? photoUrl;
  final Color tone;
  final double size;

  /// Turma: quadrado de cantos bem redondos.
  final bool square;
  final RodaPlaceMark? mark;

  /// Fundo opaco por baixo do tom (para o anel não vazar).
  final Color? opaqueOver;

  double get _radius => square ? size * 0.32 : size / 2;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim() ?? '';
    final tint = tone.withValues(alpha: 0.19);
    final over = opaqueOver;
    final place = mark;
    final face = Center(
      child: place != null
          ? CustomPaint(
              size: Size.square(size * 0.53),
              painter: _PlaceMarkPainter(place, tone),
            )
          : Text(
              initials,
              textScaler: TextScaler.noScaling,
              maxLines: 1,
              softWrap: false,
              style: rodaSora(
                size * 0.35,
                size * 0.42,
                FontWeight.w800,
                tone,
                spacing: -size * 0.0135,
              ),
            ),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: over == null ? tint : Color.alphaBlend(tint, over),
        borderRadius: BorderRadius.circular(_radius),
      ),
      child: url.isEmpty
          ? face
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => face,
              errorWidget: (_, _, _) => face,
            ),
    );
  }
}

class _PlaceMarkPainter extends CustomPainter {
  const _PlaceMarkPainter(this.mark, this.color);

  final RodaPlaceMark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    void wave(double y, double rise) => canvas.drawPath(
          Path()
            ..moveTo(2.5, y)
            ..relativeCubicTo(3.2, -rise, 6.3, -rise, 9.5, 0)
            ..relativeCubicTo(3.2, rise, 6.3, rise, 9.5, 0),
          paint,
        );
    switch (mark) {
      case RodaPlaceMark.waves:
        wave(8.5, 4);
        wave(16, 4);
      case RodaPlaceMark.sun:
        wave(18, 4.5);
        canvas
          ..drawLine(const Offset(12, 3.5), const Offset(12, 8), paint)
          ..drawLine(const Offset(4.8, 6.3), const Offset(7.5, 9.3), paint)
          ..drawLine(const Offset(19.2, 6.3), const Offset(16.5, 9.3), paint);
    }
  }

  @override
  bool shouldRepaint(_PlaceMarkPainter old) =>
      old.mark != mark || old.color != color;
}

/// Contagem de não lidas em laranja.
class RodaUnreadBadge extends StatelessWidget {
  const RodaUnreadBadge({
    super.key,
    required this.count,
    this.size = 22,
    this.fontSize = 13,
  });

  final int count;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minWidth: size),
        height: size,
        padding: EdgeInsets.symmetric(horizontal: size * 0.26),
        decoration: BoxDecoration(
          color: AppColors.brand,
          borderRadius: BorderRadius.circular(size / 2),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            count > 99 ? '99+' : '$count',
            textScaler: TextScaler.noScaling,
            style: rodaMono(
              fontSize,
              fontSize + 2,
              FontWeight.w800,
              ProfessorLinksStyle.onBrand,
              spacing: 0,
            ),
          ),
        ),
      );
}

/// Recado centralizado (vazio, erro, nada encontrado).
class RodaMessage extends StatelessWidget {
  const RodaMessage({
    super.key,
    required this.title,
    this.body,
    this.actionKey,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? body;
  final Key? actionKey;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 310),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: rodaSora(22, 28, FontWeight.w800, colors.onSurface,
                  spacing: -0.7),
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 230),
                child: Text(
                  body!,
                  textAlign: TextAlign.center,
                  style: rodaSora(
                      15, 22, FontWeight.w600, colors.onSurfaceMuted),
                ),
              ),
            ],
            if (onAction != null) ...[
              const SizedBox(height: 20),
              RodaPillButton(
                key: actionKey,
                label: actionLabel!,
                height: 50,
                fontSize: 15,
                padding: 24,
                onTap: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Degradê que apaga a lista por baixo do topo ou da doca.
class RodaFade extends StatelessWidget {
  const RodaFade({super.key, required this.height, required this.fromTop});

  final double height;
  final bool fromTop;

  static const double _soft = 16;

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    final solid = height <= _soft ? 0.0 : (height - _soft) / height;
    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: fromTop ? Alignment.topCenter : Alignment.bottomCenter,
              end: fromTop ? Alignment.bottomCenter : Alignment.topCenter,
              stops: [0, solid, 1],
              colors: [canvas, canvas, canvas.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}
