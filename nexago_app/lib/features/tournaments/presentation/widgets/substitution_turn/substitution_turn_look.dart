import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/substitution_turn/substitution_turn_copy.dart';
import '../partner_invite_seat/partner_invite_shell.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_look.dart';
import '../registration_waiting_ring/waiting_ring_gauge.dart';
import '../registration_waiting_ring/waiting_ring_look.dart';

/// O que a troca soma às medidas e cores da vaga ([SpotLook]).
abstract final class SubstitutionTurnLook {
  SubstitutionTurnLook._();

  /// A meia volta do aceite, a prévia e a volta dela.
  static const Duration turn = Duration(milliseconds: 660);
  static const Duration preview = Duration(milliseconds: 620);
  static const Duration hold = Duration(milliseconds: 2200);
  static const Duration back = Duration(milliseconds: 460);

  /// Quem não vai entrar se afasta; se a peça estava virada, ela volta antes.
  static const Duration away = Duration(milliseconds: 420);
  static const Duration undo = Duration(milliseconds: 240);

  static const Duration fade = Duration(milliseconds: 240);
  static const Duration arrive = Duration(milliseconds: 280);
  static const Duration wave = Duration(milliseconds: 460);
  static const Duration sentWave = Duration(milliseconds: 700);
  static const Curve turnCurve = Curves.easeInOutCubic;

  static const double minTarget = 48;

  /// O alvo no palco, que encolhe com a tela.
  static const double stageTarget = 58;
  static const Color green = WaitingRingLook.green;
  static const Color onGreen = WaitingRingLook.onGreen;

  static const Color _light = Color(0xFFF5F5F7);
  static const Color _dark = Color(0xFF121113);

  /// A fita em volta da dupla.
  static Color band(SpotPalette palette) =>
      palette.isDark ? _light : const Color(0xFF3A3532);

  /// O nome na fita depois do aceite.
  static Color doneLabel(SpotPalette palette) =>
      palette.isDark ? green : palette.match;

  /// O braço que leva quem sai e quem entra.
  static Color arm(SpotPalette palette) =>
      palette.isDark ? const Color(0xFF3A373C) : const Color(0xFFFBF7F1);
  static List<Color> neck(SpotPalette palette) => palette.isDark
      ? const [Color(0xFF2E2B30), Color(0xFF454147), Color(0xFF2E2B30)]
      : const [Color(0xFFEDE4D8), Color(0xFFFFFFFF), Color(0xFFEDE4D8)];
  static Color armEdge(SpotPalette palette) => palette.isDark
      ? AppColors.white.withValues(alpha: 0.26)
      : palette.caseEdge;

  static List<Color> axis(SpotPalette palette) => palette.isDark
      ? const [Color(0xFF5C585F), Color(0xFF242226)]
      : const [Color(0xFFFFFFFF), Color(0xFFEFE8DD)];
  static Color axisRim(SpotPalette palette) =>
      palette.isDark ? const Color(0xFF141315) : const Color(0xFFD9CFC1);

  /// As plaquinhas com o nome.
  static Color tag(SpotPalette palette) =>
      palette.isDark ? _dark : const Color(0xFFFFFFFF);
  static Color onTag(SpotPalette palette) =>
      palette.isDark ? _light : palette.text;
  static Color tagEdge(SpotPalette palette) => palette.isDark
      ? AppColors.white.withValues(alpha: 0.20)
      : palette.glassEdge;

  /// O fundo do anel aceso.
  static Color ringBed(SpotPalette palette) => palette.isDark
      ? const Color(0xFF2A2208)
      : Color.alphaBlend(
          PartnerSeatLook.amber.withValues(alpha: 0.22),
          palette.recess,
        );

  /// O lugar que ficou aberto.
  static Color well(SpotPalette palette) =>
      palette.isDark ? const Color(0xFF1C120D) : const Color(0xFFF6E3D3);
  static Color lockedWell(SpotPalette palette) =>
      palette.isDark ? const Color(0xFF131214) : const Color(0xFFDFD6CA);

  /// Atrás do ícone, com a troca valendo.
  static Color rowBed(SpotPalette palette) =>
      palette.isDark ? const Color(0xFF0D0C0E) : palette.recess;

  /// Texto de apoio sobre o tampo e o encaixe.
  static Color note(SpotPalette palette) => PartnerSeatLook.value(palette);

  /// A luz do momento no tampo: âmbar esperando, verde no aceite.
  static PartnerInviteLight light(
    SpotPalette palette,
    SubstitutionTurnStage stage,
  ) {
    final strength = palette.isDark ? 1.0 : 0.6;
    if (stage.isDone) {
      return PartnerInviteLight(
        color: green.withValues(alpha: 0.24 * strength),
        at: const Offset(195, 178),
        radius: 330,
      );
    }
    if (stage.isWaiting) {
      return PartnerInviteLight(
        // O âmbar puro, sobre o tampo escuro, puxa para o verde.
        color: Color.lerp(
          PartnerSeatLook.amber,
          AppColors.brand,
          0.25,
        )!.withValues(alpha: 0.18 * strength),
        at: const Offset(290, 414),
        radius: 260,
      );
    }
    return PartnerInviteLight(
      color: AppColors.white.withValues(alpha: 0.07),
      at: const Offset(290, 168),
      radius: 250,
    );
  }
}

/// Onde cada peça fica, no desenho de [width]. A origem é logo abaixo do
/// cabeçalho.
abstract final class SubstitutionTurnPlan {
  SubstitutionTurnPlan._();

  static const double width = 390;
  static const double height = 456;

  /// Com a troca valendo, só a dupla nova fica no palco.
  static const double doneHeight = 246;

  static const Rect bed = Rect.fromLTWH(14, 16, 362, 192);
  static const Rect band = Rect.fromLTWH(20, 22, 350, 180);
  static const double bandWidth = 7;
  static const double bandLabelY = 26;

  static const double discSize = 160;
  static const Offset staying = Offset(110, 112);

  /// Os discos de quem fica na equipe.
  static const double smallDisc = 74;
  static const List<Offset> trio = [
    Offset(110, 68),
    Offset(70, 135),
    Offset(150, 135),
  ];

  static const Offset axis = Offset(280, 234);
  static const double arm = 122;

  /// O braço encurta no meio do giro, para ninguém bater em quem fica.
  static const double _tuck = 38;
  static const double _shrink = 0.17;
  static const double _far = 0.9;

  static const Offset seat = Offset(280, 356);
  static const double seatRadius = 100;
  static const double wellSize = 136;
  static const double topArm = 168;
  static const double bottomArm = 156;
  static const double neckWidth = 68;

  static const Rect tongue = Rect.fromLTWH(10, 274, 300, 164);
  static const double tongueRadius = 44;
  static const Rect tongueText = Rect.fromLTWH(26, 284, 156, 146);

  /// Aonde vai quem não entra.
  static const Offset away = Offset(48, 308);
  static const double awayScale = 0.275;
  static const double awayTarget = 212;

  /// Aonde vai quem sai: a linha do aviso, embaixo do título.
  static const double outX = 44;
  static const double outScale = 0.3;

  static const Offset seal = Offset(195, 197);
  static const double sealSize = 44;

  static const WaitingRingTrack track = WaitingRingTrack(
    center: Offset(seatRadius, seatRadius),
    radius: 89,
    isOpenOnTop: true,
    spentWidth: 8,
  );

  /// 0 em repouso, 1 com a peça de lado.
  static double tilt(double angle) =>
      math.pow(math.max(0, math.sin(angle * math.pi / 180)), 0.7).toDouble();

  static double armAt(double angle) => arm - _tuck * tilt(angle);

  /// Onde está um dos dois lugares da peça, e o tamanho do disco nele. A peça
  /// gira; o que está nos discos fica em pé.
  static ({Offset at, double scale}) armSeat(
    double angle, {
    required bool isIncoming,
  }) {
    final turn = angle * math.pi / 180;
    final reach = armAt(angle) * (isIncoming ? 1 : -1);
    final share = (angle / 180).clamp(0.0, 1.0);
    final (from, to) = isIncoming ? (_far, 1.0) : (1.0, _far);
    return (
      at: axis + Offset(-reach * math.sin(turn), reach * math.cos(turn)),
      scale: from + (to - from) * share - _shrink * tilt(angle),
    );
  }
}
