import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../domain/booking_result.dart';
import '../../../../domain/pelada.dart';
import '../../booking_story/booking_result_card.dart';
import '../../booking_story/booking_story_card.dart';
import '../../dashed_rrect_painter.dart';
import '../pelada_widgets.dart';
import 'sumula_look.dart';

/// `1º de 4` na medalha: laranja cheia só para o 1º lugar; anel para as outras.
/// Tracejada enquanto o placar não vale ([counts] falso).
class SumulaMedal extends StatelessWidget {
  const SumulaMedal({
    super.key,
    required this.position,
    required this.of,
    this.counts = true,
    this.photo = 0,
  });

  final int position;
  final int of;
  final bool counts;

  /// 0 sobre o cartão do tema, 1 sobre a foto (sempre escura) da súmula aberta.
  final double photo;

  static const double size = 60;

  /// O número fica dentro de um círculo fixo: cresce até aqui e para.
  static const double _maxTextScale = 1.15;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final gold = counts && position == 1;
    final base = Color.lerp(colors.onSurface, SumulaLook.onPhoto, photo)!;
    final ink = gold ? SumulaLook.onBrand : base;
    final under = gold
        ? SumulaLook.onBrand
        : Color.lerp(SumulaLook.soft(colors), const Color(0xFFC4C4CC), photo)!;
    final ring = base.withValues(alpha: SumulaLook.ring(colors).a);

    final number = MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  text: '$position',
                  children: [
                    TextSpan(
                      text: 'º',
                      style: SumulaType.sora(
                        17,
                        line: 27,
                        weight: FontWeight.w800,
                        spacing: -1,
                      ),
                    ),
                  ],
                ),
                style: SumulaType.sora(
                  27,
                  line: 27,
                  weight: FontWeight.w800,
                  spacing: -1,
                  color: ink,
                ),
              ),
              Text(
                'de $of',
                style: SumulaType.mono(11, line: 13, color: under),
              ),
            ],
          ),
        ),
      ),
    );

    return SizedBox.square(
      dimension: size,
      child: counts
          ? CustomPaint(
              foregroundPainter: gold
                  ? const SumulaEdge(
                      top: Color(0x73FFFFFF),
                      bottom: Color(0x00FFFFFF),
                      radius: size / 2,
                    )
                  : null,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: gold ? null : base.withValues(alpha: 0.055),
                  gradient: gold
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: SumulaLook.gold,
                          stops: [0, 0.6],
                        )
                      : null,
                  border: gold ? null : Border.all(color: ring, width: 1.5),
                  boxShadow: gold
                      ? const [
                          BoxShadow(
                            color: Color(0x66000000),
                            offset: Offset(0, 6),
                            blurRadius: 12,
                            spreadRadius: -6,
                          ),
                        ]
                      : null,
                ),
                child: number,
              ),
            )
          : CustomPaint(
              painter: DashedRRectPainter(
                color: base.withValues(alpha: SumulaLook.dashes(colors).a),
                radius: size / 2,
                strokeWidth: 1.5,
              ),
              child: number,
            ),
    );
  }
}

/// `5V 2D`, a vitória em verde.
TextSpan sumulaScoreSpan(
  PeladaMine mine, {
  required Color win,
  required Color ink,
}) =>
    TextSpan(
      text: '${mine.wins}V',
      style: SumulaType.mono(
        20,
        line: 22,
        weight: FontWeight.w800,
        spacing: -0.8,
        color: win,
      ),
      children: [
        TextSpan(
          text: ' ${mine.losses}D',
          // Vão de 6 px do desenho: o espaço da fonte daria o dobro.
          style: TextStyle(color: ink, wordSpacing: -5.2),
        ),
      ],
    );

/// `saldo +18`.
TextSpan sumulaBalanceSpan(
  PeladaMine mine, {
  required Color soft,
  required Color ink,
}) =>
    TextSpan(
      text: 'saldo ',
      style: SumulaType.mono(
        11,
        line: 18,
        weight: FontWeight.w600,
        color: soft,
      ),
      children: [
        TextSpan(
          text: peladaBalanceLabel(mine.balance),
          style: TextStyle(fontWeight: FontWeight.w800, color: ink),
        ),
      ],
    );

/// O rosto de um jogador. [me] sem foto vira a silhueta clara do desenho, para
/// quem está vendo se achar na hora.
class SumulaFace extends StatelessWidget {
  const SumulaFace({
    super.key,
    required this.player,
    required this.size,
    required this.border,
    this.me = false,
  });

  final ResultPlayer player;
  final double size;
  final Color border;
  final bool me;

  @override
  Widget build(BuildContext context) {
    if (me && player.avatarUrl == null) {
      final colors = context.themeColors;
      return Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(shape: BoxShape.circle, color: border),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.onSurface,
          ),
          child: Icon(
            Icons.person_rounded,
            size: size * 0.56,
            color: SumulaLook.card(colors),
          ),
        ),
      );
    }
    // As iniciais moram num círculo fixo: não crescem com a fonte do sistema.
    return MediaQuery.withNoTextScaling(
      child: BookingStoryAvatar(
        person: player.toStoryPerson(),
        hue: resultPlayerHue(player.id),
        borderColor: border,
        size: size,
      ),
    );
  }
}

/// Rostos sobrepostos.
class SumulaFaces extends StatelessWidget {
  const SumulaFaces({
    super.key,
    required this.players,
    required this.size,
    required this.border,
    this.overlap = 7,
    this.max = 3,
    this.uid,
    this.bareFirst = false,
  });

  final List<ResultPlayer> players;
  final double size;
  final Color border;
  final double overlap;
  final int max;

  /// Quem está vendo, para a silhueta.
  final String? uid;

  /// O primeiro rosto não encobre ninguém: vai inteiro, sem o anel.
  final bool bareFirst;

  static const double _ring = 2;

  @override
  Widget build(BuildContext context) {
    final shown = players.take(max).toList();
    if (shown.isEmpty) return SizedBox(height: size);
    final step = size - overlap;
    return SizedBox(
      width: size + step * (shown.length - 1),
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, p) in shown.indexed)
            if (bareFirst && i == 0)
              // Dois pontos a mais de cada lado, no lugar do anel.
              Positioned(
                left: -_ring,
                top: -_ring,
                child: SumulaFace(
                  player: p,
                  size: size + 2 * _ring,
                  border: Colors.transparent,
                  me: p.id == uid,
                ),
              )
            else
              Positioned(
                left: step * i,
                child: SumulaFace(
                  player: p,
                  size: size,
                  border: border,
                  me: p.id == uid,
                ),
              ),
        ],
      ),
    );
  }
}

/// Seta de abrir que vira o disco de recolher: gira e ganha fundo com [open].
class SumulaToggle extends StatelessWidget {
  const SumulaToggle({super.key, required this.open});

  final double open;

  static const double size = 44;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = open.clamp(0.0, 1.0);
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        // Opaco: fica por cima da foto.
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF17171A).withValues(alpha: t),
          border: Border.all(
            color: SumulaLook.onPhoto.withValues(alpha: 0.42 * t),
            width: 1.5,
          ),
        ),
        child: Center(
          child: Transform.rotate(
            angle: open * 3.141592653589793,
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 24,
              color: Color.lerp(
                colors.onSurface.withValues(alpha: 0.72),
                SumulaLook.onPhoto,
                t,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contorno da linha que ainda não vale: âmbar, como sempre foi.
Color sumulaPendingEdge(AppThemeColors colors) =>
    PeladaStyle.pendingBorder(colors);
