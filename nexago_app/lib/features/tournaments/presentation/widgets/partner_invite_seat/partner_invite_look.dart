import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/partner_invite_seat/partner_invite_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_look.dart';
import '../registration_waiting_ring/waiting_ring_gauge.dart';
import '../registration_waiting_ring/waiting_ring_look.dart';

/// O que o convite recebido soma às medidas e cores da vaga ([SpotLook]).
abstract final class PartnerInviteLook {
  PartnerInviteLook._();

  static const Duration move = SpotLook.merge;
  static const Duration appear = Duration(milliseconds: 240);

  /// A volta das setas da calha.
  static const Duration beckon = Duration(milliseconds: 1800);

  static const double tableRadius = 44;
  static const double sheetRadius = 40;
  static const double buttonHeight = 60;
  static const double buttonRadius = 24;

  /// O tampo em que tudo está encaixado.
  static List<Color> table(SpotPalette palette) => palette.isDark
      ? const [Color(0xFF0B0A0B), Color(0xFF1A1819), Color(0xFF211F20)]
      : const [Color(0xFFFFFFFF), Color(0xFFFCFAF6), Color(0xFFF7F2EB)];
  static const List<double> tableStops = [0.08, 0.36, 1];

  static Color tableEdge(SpotPalette palette) => palette.isDark
      ? AppColors.white.withValues(alpha: 0.16)
      : palette.caseEdge;

  /// O painel que sobe do pé: o termo e a confirmação de recusar.
  static List<Color> sheet(SpotPalette palette) => palette.isDark
      ? const [Color(0xFF353133), Color(0xFF211F20)]
      : const [Color(0xFFFFFFFF), Color(0xFFFBF7F1)];

  static Color sheetEdge(SpotPalette palette) => palette.isDark
      ? AppColors.white.withValues(alpha: 0.30)
      : palette.caseEdge;

  static Color sheetShadow(SpotPalette palette) => palette.isDark
      ? AppColors.black.withValues(alpha: 0.55)
      : palette.caseShadow;

  /// Texto corrido do termo.
  static Color reading(SpotPalette palette) =>
      palette.isDark ? const Color(0xFFDAD7D7) : palette.support;

  static Color chevron(SpotPalette palette) => PartnerSeatLook.ring(palette);
}

/// A cor do momento: laranja com o lugar aberto, âmbar com pouco tempo, verde
/// no aceite e cinza quando o convite acabou.
enum PartnerInviteTone {
  open,
  low,

  /// O disco está em cima do lugar.
  inside,
  joined,
  gone;

  factory PartnerInviteTone.of(
    PartnerInviteScene scene, {
    bool isInside = false,
  }) {
    if (scene.isJoined) return joined;
    if (scene.isGone) return gone;
    if (isInside) return inside;
    return scene.isLow ? low : open;
  }

  Color get light => switch (this) {
    open || inside => AppColors.brand,
    low => PartnerSeatLook.amber,
    joined => WaitingRingLook.green,
    gone => AppColors.white,
  };

  /// A luz que o lugar joga no tampo.
  Color glow(SpotPalette palette) {
    final strength = switch (this) {
      gone => 0.05,
      inside => 0.40,
      low => 0.22,
      _ => 0.28,
    };
    // O âmbar puro, sobre o tampo escuro, puxa para o verde.
    final color = this == low
        ? Color.lerp(light, AppColors.brand, 0.4) ?? light
        : light;
    return color.withValues(alpha: palette.isDark ? strength : strength / 2);
  }

  /// O fundo do prato, em volta do lugar.
  Color dish(SpotPalette palette) {
    if (!palette.isDark) {
      return Color.alphaBlend(
        light.withValues(
          alpha: switch (this) {
            gone => 0,
            inside => 0.5,
            _ => 0.26,
          },
        ),
        palette.recess,
      );
    }
    return switch (this) {
      open => const Color(0xFF48220C),
      inside => const Color(0xFF783610),
      low => const Color(0xFF342A0E),
      joined || gone => const Color(0xFF0D0C0D),
    };
  }

  /// O lugar vazio.
  List<Color> well(SpotPalette palette) {
    if (this == gone) {
      return palette.isDark
          ? const [Color(0xFF141214), Color(0xFF141214)]
          : const [Color(0xFFDFD6CA), Color(0xFFDFD6CA)];
    }
    return palette.isDark
        ? const [Color(0xFF7A3410), Color(0xFF3A1A0A)]
        : const [Color(0xFFFFD9BF), Color(0xFFF9BE97)];
  }

  Color wellEdge(SpotPalette palette) => this == gone
      ? palette.text.withValues(alpha: 0.14)
      : (palette.isDark ? const Color(0xFFFF8A4A) : AppColors.brand).withValues(
          alpha: 0.75,
        );

  Color wellText(SpotPalette palette) =>
      this == gone ? palette.support : palette.text;
}

/// Onde cada peça fica, no desenho de [width]. A origem é logo abaixo do
/// cabeçalho; tudo cresce ou encolhe junto com a largura da tela.
@immutable
class PartnerInvitePlan {
  const PartnerInvitePlan({this.squeeze = 0});

  /// Encurta a calha em tela baixa, para o disco aparecer sem rolar.
  factory PartnerInvitePlan.forHeight(double available) =>
      PartnerInvitePlan(squeeze: (_height - available).clamp(0, _maxSqueeze));

  final double squeeze;

  static const double width = 390;
  static const double _height = 592;
  static const double _maxSqueeze = 44;

  double get height => _height - squeeze;

  static const double titleTop = 8;
  static const double titleHeight = 42;

  static const Offset inviter = Offset(122, 164);
  static const double inviterSize = 200;
  static const double inviterBed = 216;

  static const Offset seat = Offset(286, 248);
  static const double seatSize = 112;
  static const double dishSize = 172;

  /// A esta distância do lugar o disco é puxado para dentro.
  static const double magnet = 74;

  static const double laneWidth = 58;
  static const double laneTop = 296;
  static const double dockBed = 124;
  Offset get dock => Offset(seat.dx, 500 - squeeze);
  double get hintTop => dock.dy + 67;

  static const double infoTop = 290;
  static const double infoLeft = 20;
  static const double infoWidth = 206;

  /// Os dois juntos, depois do aceite.
  static const Offset inviterJoined = Offset(121, 136);
  static const Offset inviteeJoined = Offset(269, 192);
  static const double joinedSize = 152;
  static const Offset _joinedCenter = Offset(195, 164);
  static const double joinedTurn = 20.7 * math.pi / 180;
  static final Rect joinedBed = Rect.fromCenter(
    center: _joinedCenter,
    width: 362,
    height: 198,
  );
  static final Rect joinedLoop = joinedBed.deflate(8);
  static final Rect joinedLoopStart = Rect.fromCenter(
    center: _joinedCenter,
    width: 260,
    height: 182,
  );
  static const Offset seal = Offset(170, 231);

  /// O palco recolhido em cima do termo.
  static const double termScale = 0.64;
  static const Offset termShift = Offset(72, -33);
  static const double termPeek = 214;

  static const double _shortPlate = 104;
  static const double _longPlate = 116;
  static const double _plateHeight = 34;
  static const int _longLabel = 9;

  /// A plaquinha do tempo, na abertura do anel.
  static Rect plate(String label) => Rect.fromCenter(
    center: Offset(seat.dx, 177),
    width: isLongPlate(label) ? _longPlate : _shortPlate,
    height: _plateHeight,
  );
  static bool isLongPlate(String label) => label.length > _longLabel;

  static const WaitingRingTrack track = WaitingRingTrack(
    center: seat,
    radius: 71,
    isOpenOnTop: true,
    litWidth: 9,
    spentWidth: 8,
  );
  static double openingFor(String label) =>
      math.asin((plate(label).width / 2 + 7) / track.radius);

  @override
  bool operator ==(Object other) =>
      other is PartnerInvitePlan && other.squeeze == squeeze;

  @override
  int get hashCode => squeeze.hashCode;
}
