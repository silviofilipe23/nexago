import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_look.dart';
import '../registration_waiting_ring/waiting_ring_look.dart';

/// O que a troca soma às medidas e cores da vaga ([SpotLook]).
abstract final class PartnerSwapLook {
  PartnerSwapLook._();

  /// A largura em que as cenas são desenhadas; elas acompanham a da tela.
  static const double planWidth = 390;

  static const Duration move = SpotLook.merge;
  static const Duration appear = Duration(milliseconds: 260);

  /// As setas do canal, da de baixo para a de cima.
  static const Duration beckon = Duration(milliseconds: 1800);

  /// O disco passa um pouco do lugar e volta.
  static const Curve spring = Cubic(0.24, 1.32, 0.42, 1);

  /// A esta distância do lugar o disco entra nele.
  static const double near = 96;

  /// Puxar mais do que isto tira a pessoa do lugar.
  static const double pull = 64;

  static const double buttonRadius = 22;
  static const double buttonHeight = 60;

  /// Texto de apoio em cima do tampo.
  static Color note(SpotPalette palette) =>
      palette.isDark ? const Color(0xFFC9C5C4) : palette.support;

  static Color reading(SpotPalette palette) =>
      palette.isDark ? const Color(0xFFDAD6D5) : palette.support;
}

/// A cor do momento, no tampo e nos ícones.
enum PartnerSwapTone {
  /// O lugar aceso.
  open,
  waiting,
  done,

  /// Sem nada aceso: recusou, venceu, chaves publicadas, apontar quem sai.
  rest;

  Color get light => switch (this) {
    open => AppColors.brand,
    waiting => PartnerSeatLook.amber,
    done => WaitingRingLook.green,
    rest => const Color(0xFFC8BEB9),
  };

  /// A luz no tampo.
  Color glow(SpotPalette palette) {
    final strength = switch (this) {
      open => 0.32,
      waiting => 0.22,
      done => 0.30,
      rest => 0.07,
    };
    return light.withValues(alpha: palette.isDark ? strength : strength / 2);
  }

  /// O ícone das notas embaixo do tampo.
  Color ink(SpotPalette palette) => switch (this) {
    open => palette.accent,
    waiting => palette.pending,
    done => palette.match,
    rest => palette.support,
  };
}
