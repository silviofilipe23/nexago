import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/registration_waiting_ring/waiting_ring_copy.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_look.dart';

/// O que a espera soma às medidas e cores da vaga ([SpotLook]).
abstract final class WaitingRingLook {
  WaitingRingLook._();

  static const Duration move = Duration(milliseconds: 380);

  /// O anel escorrendo de cheio até o que resta.
  static const Duration drain = Duration(milliseconds: 500);

  /// O aceite: o anel fecha, abraça os dois e a linha enche. Cabe nos 1,5 s
  /// em que a tela fica de pé antes de seguir.
  static const Duration close = Duration(milliseconds: 300);
  static const Duration join = Duration(milliseconds: 320);
  static const Duration embrace = Duration(milliseconds: 420);
  static const Duration wave = Duration(milliseconds: 620);
  static const Duration seal = Duration(milliseconds: 340);
  static const Duration afterJoin = Duration(milliseconds: 240);
  static const Duration fill = Duration(milliseconds: 700);

  /// A respiração do brilho; mais curta com pouco tempo.
  static const Duration breath = Duration(milliseconds: 4200);
  static const Duration shortBreath = Duration(milliseconds: 2400);

  static const Duration fade = Duration(milliseconds: 220);

  static const Color green = AppColors.win;
  static const Color onGreen = Color(0xFF04150C);

  static const LinearGradient danger = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, 0.6],
    colors: [Color(0xFFFF7377), Color(0xFFFF5A5F)],
  );
  static const Color onDanger = Color(0xFF14090A);

  /// O texto sobre o âmbar translúcido.
  static Color onAmberTint(SpotPalette palette) =>
      palette.isDark ? const Color(0xFFF7DC8C) : palette.pending;

  /// Um gomo aceso: no claro o âmbar puro some no encaixe bege.
  static Color lit(SpotPalette palette, {required bool isDim}) {
    if (!palette.isDark) {
      return isDim ? const Color(0xFFB99A5C) : const Color(0xFFA87200);
    }
    return isDim ? const Color(0xFFB8943A) : AppColors.pending;
  }

  static Color spent(SpotPalette palette) =>
      palette.text.withValues(alpha: 0.15);

  static Color doneNote(SpotPalette palette) =>
      palette.isDark ? const Color(0xFF7FE3B0) : palette.match;

  static Color notice(SpotPalette palette) =>
      palette.isDark ? const Color(0xFFE2DFDE) : palette.text;

  /// A barra de ações e a parte dela em relevo.
  static List<Color> dock(SpotPalette palette) => palette.isDark
      ? const [Color(0xFF29282C), Color(0xFF1C1B1F)]
      : const [Color(0xFFEFE8DD), Color(0xFFE6DDD0)];
  static List<Color> dockRaised(SpotPalette palette) => palette.isDark
      ? const [Color(0xFF4B494F), Color(0xFF3A383D)]
      : const [Color(0xFFFFFFFF), Color(0xFFFBF7F1)];

  /// A luz que a ação principal joga embaixo dela.
  static const List<BoxShadow> accentGlow = [
    BoxShadow(color: Color(0x59FF6A1A), offset: Offset(0, 8), blurRadius: 18),
  ];
}

/// Onde cada peça fica, no desenho de [size]. A vaga inteira cresce ou encolhe
/// junto com a largura da tela.
abstract final class WaitingRingPlan {
  WaitingRingPlan._();

  static const Size size = Size(358, 209);
  static const double centerY = 103;
  static const Offset seat = Offset(239, centerY);
  static const double radius = 87;

  static Rect _disc(double x, double y, double radius) =>
      Rect.fromCircle(center: Offset(x, y), radius: radius);

  static final Rect athlete = _disc(81, centerY, 56);
  static final Rect athleteJoined = _disc(110, centerY, 68);
  static final Rect guest = _disc(239, centerY, 72);
  static final Rect guestJoined = _disc(248, centerY, 68);

  /// Fora do lugar: na confirmação e na ponta do dedo.
  static final Rect guestLifted = _disc(259, 87, 64);
  static final Rect guestHeld = _disc(239, centerY, 69);
  static const double liftedTurn = 9 / 360;

  static final Rect open = _disc(239, centerY, 88);
  static final Rect openInRing = guest;

  static const Rect loop = Rect.fromLTWH(25, 18, 308, 170);
  static const Rect loopStart = Rect.fromLTWH(147, 11, 184, 184);
  static final Rect seal = _disc(179, 161, 22);

  static const double _longPlate = 142;
  static const double _shortPlate = 108;
  static const int _longLabel = 9;

  /// A plaquinha do tempo, na abertura do anel.
  static Rect plate(String? label) => Rect.fromLTWH(
    seat.dx - _plateWidth(label) / 2,
    173,
    _plateWidth(label),
    36,
  );
  static double _plateWidth(String? label) =>
      isLongPlate(label) ? _longPlate : _shortPlate;
  static bool isLongPlate(String? label) => (label?.length ?? 0) > _longLabel;

  /// Meio ângulo da abertura que a plaquinha ocupa.
  static double openingFor(String? label) =>
      math.asin((_plateWidth(label) / 2 + _plateGap) / radius);
  static const double _plateGap = 9;
}

/// A cor que a vaga espalha em cada estado: âmbar esperando, verde no aceite e
/// laranja com o lugar aberto.
@immutable
class WaitingRingTone {
  const WaitingRingTone({
    required this.halo,
    required this.glow,
    required this.plate,
    required this.edgeTop,
    required this.edge,
    required this.aura,
  });

  factory WaitingRingTone.of(
    SpotPalette palette, {
    required WaitingRingStage stage,
    required bool isLow,
    required bool isDim,
    required bool isJoined,
  }) {
    final isAccepted = stage.isAccepted;
    final base = isAccepted
        ? WaitingRingLook.green
        : stage.isGone
        ? AppColors.brand
        : PartnerSeatLook.amber;
    final strength =
        (isLow || isDim ? _weak : 1.0) * (palette.isDark ? 1 : _onLight);
    return WaitingRingTone(
      halo: base.withValues(alpha: (isAccepted ? 0.30 : 0.24) * strength),
      glow: base.withValues(alpha: (isAccepted ? 0.34 : 0.22) * strength),
      plate: isJoined ? palette.recess : _plate(palette, stage, isLow: isLow),
      edgeTop: !isAccepted
          ? palette.caseEdgeTop
          : palette.isDark
          ? const Color(0x8C96F0BE)
          : palette.match.withValues(alpha: 0.45),
      edge: isAccepted ? base.withValues(alpha: 0.30) : palette.caseEdge,
      aura: base.withValues(alpha: isJoined ? 0.22 : 0),
    );
  }

  /// A luz do fundo da tela.
  final Color halo;

  /// A luz no tampo do estojo.
  final Color glow;

  /// O meio do prato, embaixo do disco.
  final Color plate;
  final Color edgeTop;
  final Color edge;
  final Color aura;

  static const double _weak = 0.55;
  static const double _onLight = 0.7;

  static Color _plate(
    SpotPalette palette,
    WaitingRingStage stage, {
    required bool isLow,
  }) {
    if (!palette.isDark) {
      final tone = stage.isAccepted
          ? WaitingRingLook.green
          : stage.isGone
          ? AppColors.brand
          : PartnerSeatLook.amber;
      return Color.alphaBlend(
        tone.withValues(alpha: isLow ? 0.16 : 0.34),
        palette.recess,
      );
    }
    if (stage.isAccepted) return const Color(0xFF0C2C1C);
    if (stage.isGone) return const Color(0xFF3A1A0A);
    return isLow ? const Color(0xFF181409) : const Color(0xFF423512);
  }

  static WaitingRingTone lerp(WaitingRingTone a, WaitingRingTone b, double t) {
    Color mix(Color from, Color to) => Color.lerp(from, to, t) ?? to;
    return WaitingRingTone(
      halo: mix(a.halo, b.halo),
      glow: mix(a.glow, b.glow),
      plate: mix(a.plate, b.plate),
      edgeTop: mix(a.edgeTop, b.edgeTop),
      edge: mix(a.edge, b.edge),
      aura: mix(a.aura, b.aura),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WaitingRingTone &&
      other.halo == halo &&
      other.glow == glow &&
      other.plate == plate &&
      other.edgeTop == edgeTop &&
      other.edge == edge &&
      other.aura == aura;

  @override
  int get hashCode => Object.hash(halo, glow, plate, edgeTop, edge, aura);
}

class _ToneTween extends Tween<WaitingRingTone> {
  _ToneTween({super.end});

  @override
  WaitingRingTone lerp(double t) =>
      WaitingRingTone.lerp(begin ?? end!, end!, t);
}

/// Leva a cor da vaga de um estado ao outro.
class WaitingRingToneBuilder extends StatelessWidget {
  const WaitingRingToneBuilder({
    super.key,
    required this.tone,
    required this.builder,
    this.child,
  });

  final WaitingRingTone tone;
  final ValueWidgetBuilder<WaitingRingTone> builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<WaitingRingTone>(
    tween: _ToneTween(end: tone),
    duration: SpotLook.motion(context, WaitingRingLook.move),
    curve: SpotLook.curve,
    builder: builder,
    child: child,
  );
}
