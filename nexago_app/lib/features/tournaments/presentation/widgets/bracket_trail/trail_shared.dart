import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../nexa_duo_avatars.dart';
import '../tournament_match_card_premium_skin.dart';
import 'trail_labels.dart';

/// Tons da trilha que dependem do tema.
extension TrailTones on AppThemeColors {
  /// Laranja de TEXTO: no escuro, o tom claro da marca, que lê melhor em corpo
  /// pequeno; no claro, o laranja profundo.
  Color get trailAccent => isDark ? brandHover : brandText;

  /// Ouro e bronze como texto. No branco os metais do card somem.
  Color get trailGold =>
      isDark ? kMatchCardGold : Color.lerp(kMatchCardGold, black, 0.55)!;
  Color get trailBronze =>
      isDark ? kMatchCardBronze : Color.lerp(kMatchCardBronze, black, 0.42)!;

  /// Texto de apoio que o atleta precisa LER, um degrau acima do apagado.
  Color get trailSoft => Color.lerp(onSurfaceMuted, onSurface, 0.35)!;

  /// O que ainda não aconteceu: trilho e marcador tracejados.
  Color get trailPending => onSurfaceMuted.withValues(alpha: 0.7);
}

/// Toque com resposta de app: encolhe e apaga de leve sob o dedo.
class TrailPressable extends StatefulWidget {
  const TrailPressable({
    super.key,
    required this.onTap,
    required this.semanticLabel,
    required this.child,
    this.scale = 0.98,
  });

  final VoidCallback onTap;

  /// Lido no lugar do conteúdo, que em pedaços soltos não faz frase.
  final String semanticLabel;
  final Widget child;
  final double scale;

  @override
  State<TrailPressable> createState() => _TrailPressableState();
}

class _TrailPressableState extends State<TrailPressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : AppMotion.fast;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        child: AnimatedScale(
          scale: _down && !still ? widget.scale : 1,
          duration: duration,
          curve: AppMotion.curve,
          child: AnimatedOpacity(
            opacity: _down ? 0.8 : 1,
            duration: duration,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// "SEU PRÓXIMO JOGO" de um lado, "#25 · QUARTAS" do outro. Quebra em duas
/// linhas quando a letra cresce, em vez de cortar.
class TrailEyebrow extends StatelessWidget {
  const TrailEyebrow({
    super.key,
    required this.left,
    this.right = '',
    this.leftColor,
    this.rightColor,
    this.leading,
  });

  final String left;
  final String right;
  final Color? leftColor;
  final Color? rightColor;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final style = AppTypography.mono(
      fontSize: 11,
      letterSpacing: 1,
      height: 14 / 11,
    );
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 7)],
              Flexible(
                child: Text(
                  left.toUpperCase(),
                  style: style.copyWith(color: leftColor ?? colors.trailAccent),
                ),
              ),
            ],
          ),
          if (right.isNotEmpty)
            Text(
              right.toUpperCase(),
              style: style.copyWith(color: rightColor ?? colors.onSurfaceMuted),
            ),
        ],
      ),
    );
  }
}

/// Os rostos da equipe ou, na vaga ainda aberta, os contornos vazios dela.
class TrailAvatars extends StatelessWidget {
  const TrailAvatars({
    super.key,
    required this.side,
    this.size = 36,
    this.onBrand = false,
  });

  final TrailSide side;
  final double size;

  /// Sobre o laranja: iniciais em laranja no preto, como no bilhete.
  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    if (side.defined && side.players.isNotEmpty) {
      final shown = side.players.take(2).toList();
      // Menos sobreposição que o par do kit: ali a segunda bolinha cobre a
      // última letra da primeira quando não há foto.
      final step = size * 0.8;
      return SizedBox(
        width: size + step * (shown.length - 1),
        height: size,
        child: Stack(
          children: [
            for (final (i, player) in shown.indexed)
              Positioned(
                left: step * i,
                child: _Face(player: player, size: size, onBrand: onBrand),
              ),
          ],
        ),
      );
    }
    final color = colors.onSurfaceMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 2; i++)
          Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
            child: CustomPaint(
              painter: TrailDashedCirclePainter(color: color, stroke: 1.5),
              child: SizedBox.square(
                dimension: size,
                child: Icon(
                  Icons.person_outline_rounded,
                  size: size * 0.5,
                  color: color,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Com foto, o avatar do kit (mesma regra de carregamento e reserva). Sem
/// foto, iniciais em tom neutro: o degradê laranja/verde do kit disputaria com
/// o laranja do lado do atleta e com o verde de vitória.
class _Face extends StatelessWidget {
  const _Face({
    required this.player,
    required this.size,
    required this.onBrand,
  });

  final TournamentMatchCardPlayerViewModel player;
  final double size;
  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    if ((player.avatarUrl ?? '').trim().isNotEmpty) {
      return NexaDuoAvatars(players: [player], size: size);
    }
    final colors = context.themeColors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onBrand
            ? AppColors.canvas
            : Color.alphaBlend(
                colors.onSurface.withValues(alpha: 0.16),
                colors.surfaceSheet,
              ),
        border: Border.all(
          color: onBrand ? AppColors.brand : colors.surfaceRaised,
          width: size > 30 ? 2 : 1.5,
        ),
      ),
      child: Text(
        player.initials,
        maxLines: 1,
        // Decorativo e preso ao círculo: não cresce com a letra do sistema.
        textScaler: TextScaler.noScaling,
        style: AppTypography.soraRegular(
          fontSize: size * 0.33,
          color: onBrand ? AppColors.brandHover : colors.onSurface,
        ),
      ),
    );
  }
}

class TrailDashedCirclePainter extends CustomPainter {
  const TrailDashedCirclePainter({required this.color, required this.stroke});

  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    // Número inteiro de traços: não sobra um pedaço torto no fecho.
    final dashes = math.max(6, (2 * math.pi * radius / 7).round());
    final sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.58, false, paint);
    }
  }

  @override
  bool shouldRepaint(TrailDashedCirclePainter old) =>
      old.color != color || old.stroke != stroke;
}

/// A quadra vista de cima: linha interna acompanhando a borda. É a assinatura
/// do bilhete do jogo e dos cartões de desfecho.
class TrailCourtPainter extends CustomPainter {
  const TrailCourtPainter({
    required this.fill,
    required this.line,
    this.rightFill,
    this.rightLine,
    this.gradient,
  });

  final Color fill;
  final Color line;

  /// Com valor, a metade direita ganha cor própria (o lado do adversário).
  final Color? rightFill;
  final Color? rightLine;
  final Gradient? gradient;

  static const double inset = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(AppRadii.lg)),
      );
    final base = Paint()..color = fill;
    if (gradient != null) base.shader = gradient!.createShader(rect);
    // Só a metade dela: por baixo da outra, a cor vazaria no canto arredondado.
    canvas.drawRect(
      rightFill == null
          ? rect
          : Rect.fromLTRB(0, 0, size.width / 2, size.height),
      base,
    );

    final inner = RRect.fromRectAndRadius(
      rect.deflate(inset),
      const Radius.circular(AppRadii.lg - inset),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = line;

    final other = rightFill;
    if (other == null) {
      canvas.drawRRect(inner, stroke);
    } else {
      final right = Rect.fromLTRB(size.width / 2, 0, size.width, size.height);
      final left = Rect.fromLTRB(0, 0, size.width / 2, size.height);
      canvas
        ..drawRect(right, Paint()..color = other)
        ..save()
        ..clipRect(left)
        ..drawRRect(inner, stroke)
        ..restore()
        ..save()
        ..clipRect(right)
        ..drawRRect(inner, stroke..color = rightLine ?? line)
        ..restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TrailCourtPainter old) =>
      old.fill != fill ||
      old.line != line ||
      old.rightFill != rightFill ||
      old.rightLine != rightLine ||
      old.gradient != gradient;
}

/// A rede: faixa do fundo da tela com a trama tracejada no meio.
class TrailNet extends StatelessWidget {
  const TrailNet({super.key, required this.axis});

  final Axis axis;

  static const double thickness = 6;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      painter: _NetPainter(
        axis: axis,
        gap: colors.canvas,
        mesh: colors.onSurface,
      ),
      child: axis == Axis.vertical
          ? const SizedBox(width: thickness)
          : const SizedBox(height: thickness, width: double.infinity),
    );
  }
}

class _NetPainter extends CustomPainter {
  const _NetPainter({
    required this.axis,
    required this.gap,
    required this.mesh,
  });

  final Axis axis;
  final Color gap;
  final Color mesh;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = gap);
    final paint = Paint()
      ..color = mesh
      ..strokeWidth = 2;
    final vertical = axis == Axis.vertical;
    final length = vertical ? size.height : size.width;
    for (var at = 1.0; at < length; at += 6) {
      final end = math.min(at + 3, length);
      canvas.drawLine(
        vertical ? Offset(size.width / 2, at) : Offset(at, size.height / 2),
        vertical ? Offset(size.width / 2, end) : Offset(end, size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_NetPainter old) =>
      old.axis != axis || old.gap != gap || old.mesh != mesh;
}

/// Cartão em duas partes separadas pela rede deitada: em cima a notícia,
/// embaixo os dados. Serve à chamada de quadra e a todos os desfechos.
class TrailStackedTicket extends StatelessWidget {
  const TrailStackedTicket({
    super.key,
    required this.fill,
    required this.line,
    required this.top,
    required this.bottom,
    this.gradient,
  });

  final Color fill;
  final Color line;
  final Gradient? gradient;
  final Widget top;
  final Widget bottom;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: TrailCourtPainter(fill: fill, line: line, gradient: gradient),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), child: top),
          const TrailNet(axis: Axis.horizontal),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: bottom,
          ),
        ],
      ),
    );
  }
}
