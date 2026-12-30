import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/registration_wallet/wallet_deadline.dart';
import '../../../domain/registration_wallet/wallet_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_look.dart';

/// Medidas e tempos da carteira. As medidas são as da largura 390.
abstract final class WalletLook {
  WalletLook._();

  static const double margin = 16;
  static const double cardRadius = 30;
  static const double tileRadius = 18;
  static const double buttonHeight = 58;
  static const double buttonRadius = 23;
  static const double link = 44;
  static const double sheetRadius = 40;

  /// Dinheiro e relógio não dançam quando um algarismo muda.
  static const List<FontFeature> figures = [FontFeature.tabularFigures()];

  static const Duration move = Duration(milliseconds: 320);
  static const Duration swap = Duration(milliseconds: 190);
  static const Duration slide = Duration(milliseconds: 300);
  static const Duration fade = Duration(milliseconds: 220);

  /// A mola dos cartões e do bolso: passa um pouco e volta.
  static const Curve spring = Cubic(0.2, 1.2, 0.3, 1);
  static const Curve drop = Cubic(0.3, 0, 0.5, 1);

  static const Color pix = Color(0xFF32BCAD);
  static const Color green = Color(0xFF2BD17E);
  static const Color onGreen = Color(0xFF04150C);
  static const Color amber = PartnerSeatLook.amber;
  static const Color onAmber = PartnerSeatLook.onAmber;

  /// Tinta sobre papel e cartão claro, igual nos dois temas.
  static const Color ink = Color(0xFF141416);
  static const Color inkSupport = Color(0xFF46464E);
  static const Color paperPaid = Color(0xFF0B6B3C);
}

/// As cores do que está em volta dos cartões, em cada tema. Os cartões e os
/// recibos são objetos: não mudam com o tema.
@immutable
class WalletPalette {
  const WalletPalette._({
    required this.isDark,
    required this.canvas,
    required this.machine,
    required this.machineEdge,
    required this.machineShadow,
    required this.slot,
    required this.slotLight,
    required this.unlit,
    required this.idle,
    required this.text,
    required this.support,
    required this.clock,
    required this.secured,
    required this.pocket,
    required this.pocketEdge,
    required this.pocketShadow,
    required this.tile,
    required this.tileShade,
    required this.tileLight,
    required this.placeholder,
    required this.track,
    required this.trackOn,
    required this.knob,
    required this.knobOn,
    required this.neutral,
    required this.neutralEdge,
    required this.link,
    required this.warning,
    required this.errorFill,
    required this.errorEdge,
    required this.errorText,
    required this.lapseFill,
    required this.lapseEdge,
    required this.lapseText,
    required this.sheet,
    required this.sheetEdge,
    required this.solid,
    required this.onSolid,
    required this.danger,
  });

  factory WalletPalette.of(BuildContext context) =>
      context.themeColors.isDark ? _dark : _light;

  final bool isDark;
  final List<Color> canvas;

  /// O painel de cima, com a fenda.
  final List<Color> machine;
  final Color machineEdge;
  final Color machineShadow;
  final Color slot;
  final Color slotLight;

  /// Gomo apagado e gomo sem prazo.
  final Color unlit;
  final Color idle;

  final Color text;
  final Color support;
  final Color clock;
  final Color secured;

  final List<Color> pocket;
  final Color pocketEdge;
  final Color pocketShadow;

  /// O que é cavado no bolso.
  final Color tile;
  final Color tileShade;
  final Color tileLight;
  final Color placeholder;
  final Color track;
  final Color trackOn;
  final Color knob;
  final Color knobOn;

  final List<Color> neutral;
  final Color neutralEdge;
  final Color link;

  /// O que falta informar.
  final Color warning;
  final Color errorFill;
  final Color errorEdge;
  final Color errorText;
  final Color lapseFill;
  final Color lapseEdge;
  final Color lapseText;

  final List<Color> sheet;
  final Color sheetEdge;

  /// Botão claro no escuro, escuro no claro.
  final Color solid;
  final Color onSolid;
  final Color danger;

  /// Onde o degradê do bolso muda, em altura.
  static const List<double> pocketStops = [0, 144, 306];

  static const WalletPalette _dark = WalletPalette._(
    isDark: true,
    canvas: [Color(0xFF0C0B0C), Color(0xFF050506)],
    machine: [Color(0xFF0B0A0B), Color(0xFF1C1A1C), Color(0xFF2A2729)],
    machineEdge: Color(0x33FFFFFF),
    machineShadow: Color(0xA6000000),
    slot: Color(0xFF050405),
    slotLight: Color(0x38FFFFFF),
    unlit: Color(0x21FFFFFF),
    idle: Color(0x57FFFFFF),
    text: Color(0xFFF5F5F7),
    support: Color(0xFFB8B8C0),
    clock: WalletLook.amber,
    secured: WalletLook.green,
    pocket: [Color(0xFF383437), Color(0xFF242124), Color(0xFF151315)],
    pocketEdge: Color(0x57FFFFFF),
    pocketShadow: Color(0x6B000000),
    tile: Color(0xFF100E10),
    tileShade: Color(0x99000000),
    tileLight: Color(0x24FFFFFF),
    placeholder: Color(0xFF8B8890),
    track: Color(0xFF2B282D),
    trackOn: Color(0xFFF5F5F7),
    knob: Color(0xFFD0CDD0),
    knobOn: WalletLook.ink,
    neutral: [Color(0xFF373437), Color(0xFF242124)],
    neutralEdge: Color(0x2EFFFFFF),
    link: Color(0xFFD0CDD0),
    warning: WalletLook.amber,
    errorFill: Color(0xFF2B1416),
    errorEdge: Color(0x80FF7A7E),
    errorText: Color(0xFFFFB3B5),
    lapseFill: Color(0xFF2B2310),
    lapseEdge: Color(0x80F4C543),
    lapseText: Color(0xFFFFDF8A),
    sheet: [Color(0xFF353133), Color(0xFF211F20)],
    sheetEdge: Color(0x4DFFFFFF),
    solid: Color(0xFFF5F5F7),
    onSolid: Color(0xFF0A0A0A),
    danger: Color(0xFFFF9A9D),
  );

  static const WalletPalette _light = WalletPalette._(
    isDark: false,
    canvas: [Color(0xFFF6F0E7), Color(0xFFEBE2D5)],
    machine: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFFF8F3EB)],
    machineEdge: Color(0x24181008),
    machineShadow: Color(0x2E4A2A10),
    slot: Color(0xFF1B1816),
    slotLight: Color(0xFFFFFFFF),
    unlit: Color(0x2EFFFFFF),
    idle: Color(0x70FFFFFF),
    text: Color(0xFF17130F),
    support: Color(0xFF57524D),
    clock: Color(0xFF7A5200),
    secured: Color(0xFF0B6B3C),
    pocket: [Color(0xFFFFFFFF), Color(0xFFFBF7F1), Color(0xFFF4EDE3)],
    pocketEdge: Color(0x26181008),
    pocketShadow: Color(0x384A2A10),
    tile: Color(0xFFEEE6DB),
    tileShade: Color(0x384A2A10),
    tileLight: Color(0xFFFFFFFF),
    placeholder: Color(0xFF6B645C),
    track: Color(0xFFC9BFB1),
    trackOn: Color(0xFF17130F),
    knob: Color(0xFFFFFFFF),
    knobOn: Color(0xFFFFFFFF),
    neutral: [Color(0xFFFFFFFF), Color(0xFFF4EDE3)],
    neutralEdge: Color(0x2E181008),
    link: Color(0xFF4A443E),
    warning: Color(0xFF7A5200),
    errorFill: Color(0xFFFFE9E9),
    errorEdge: Color(0x66C0262B),
    errorText: Color(0xFF9B1C21),
    lapseFill: Color(0xFFFFF3D3),
    lapseEdge: Color(0x807A5200),
    lapseText: Color(0xFF5E4000),
    sheet: [Color(0xFFFFFFFF), Color(0xFFFBF7F1)],
    sheetEdge: Color(0x1F181008),
    solid: Color(0xFF17130F),
    onSolid: Color(0xFFFFFFFF),
    danger: Color(0xFF9B1C21),
  );

  /// A luz que a fenda joga na tela.
  Color glow(WalletLight light) {
    final strength = isDark ? 1.0 : 0.9;
    return switch (light) {
      WalletLight.out => AppColors.white.withValues(alpha: isDark ? 0.05 : 0),
      WalletLight.secured => WalletLook.green.withValues(
        alpha: 0.26 * strength,
      ),
      WalletLight.open => AppColors.white.withValues(alpha: 0.10),
      WalletLight.low => const Color(
        0xFFFF9628,
      ).withValues(alpha: 0.34 * strength),
      WalletLight.counting => WalletLook.amber.withValues(
        alpha: 0.18 * strength,
      ),
    };
  }
}

/// De que é feito um cartão.
@immutable
class WalletMaterial {
  const WalletMaterial._({
    required this.isDark,
    required this.face,
    required this.ink,
    required this.support,
    required this.recess,
    required this.recessEdge,
    required this.thumb,
    required this.onThumb,
    required this.engraving,
    required this.shine,
    required this.reflection,
    required this.edge,
    required this.ring,
    required this.pending,
    required this.done,
  });

  factory WalletMaterial.of(WalletCard card, {bool isOut = false}) {
    if (isOut) return _spent;
    return switch (card) {
      WalletCard.pix => _paper,
      WalletCard.card => _graphite,
      WalletCard.free => _amber,
    };
  }

  final bool isDark;
  final List<Color> face;
  final Color ink;
  final Color support;

  /// A calha da escolha e o pino que anda nela.
  final Color recess;
  final Color recessEdge;
  final List<Color> thumb;
  final Color onThumb;
  final Color engraving;
  final Color shine;

  /// Quanto da luz da fenda o cartão devolve.
  final double reflection;
  final Color edge;
  final Color ring;

  /// Passo que falta e passo dado.
  final Color pending;
  final Color done;

  static const List<double> stops = [0, 0.42, 1];

  static const WalletMaterial _paper = WalletMaterial._(
    isDark: false,
    face: [Color(0xFFFFFFFF), Color(0xFFEDEDF1), Color(0xFFCDCDD5)],
    ink: WalletLook.ink,
    support: WalletLook.inkSupport,
    recess: Color(0xFFD3D3DA),
    recessEdge: Color(0xCCFFFFFF),
    thumb: [Color(0xFF34343A), Color(0xFF18181B)],
    onThumb: Color(0xFFFFFFFF),
    engraving: Color(0x0E141428),
    shine: Color(0xBFFFFFFF),
    reflection: 0.30,
    edge: Color(0xFFFFFFFF),
    ring: Color(0x80FFFFFF),
    pending: Color(0x5C141416),
    done: WalletLook.ink,
  );

  static const WalletMaterial _graphite = WalletMaterial._(
    isDark: true,
    face: [Color(0xFF4A474E), Color(0xFF343137), Color(0xFF232125)],
    ink: Color(0xFFF5F5F7),
    support: Color(0xFFECEAEE),
    recess: Color(0xFF1A181C),
    recessEdge: Color(0x24FFFFFF),
    thumb: [Color(0xFFFFFFFF), Color(0xFFD9D9E0)],
    onThumb: WalletLook.ink,
    engraving: Color(0x0EFFFFFF),
    shine: Color(0x1AFFFFFF),
    reflection: 0.18,
    edge: Color(0x75FFFFFF),
    ring: Color(0x1FFFFFFF),
    pending: Color(0x66FFFFFF),
    done: Color(0xFFF5F5F7),
  );

  /// A inscrição grátis de embaixador: o laranja da marca, claro o bastante
  /// para a tinta preta.
  static const WalletMaterial _amber = WalletMaterial._(
    isDark: false,
    face: [Color(0xFFFFB07A), Color(0xFFFF8E47), Color(0xFFF97A2A)],
    ink: WalletLook.ink,
    support: Color(0xFF2E1505),
    recess: Color(0xFFE8763A),
    recessEdge: Color(0x66FFFFFF),
    thumb: [Color(0xFF34343A), Color(0xFF18181B)],
    onThumb: Color(0xFFFFFFFF),
    engraving: Color(0x14381400),
    shine: Color(0x59FFFFFF),
    reflection: 0,
    edge: Color(0x99FFFFFF),
    ring: Color(0x40FFFFFF),
    pending: Color(0x5C141416),
    done: WalletLook.ink,
  );

  /// O cartão que não serve mais.
  static const WalletMaterial _spent = WalletMaterial._(
    isDark: false,
    face: [Color(0xFFA9A9B0), Color(0xFF96969E), Color(0xFF83838B)],
    ink: WalletLook.ink,
    support: WalletLook.ink,
    recess: Color(0xFF8E8E96),
    recessEdge: Color(0x33FFFFFF),
    thumb: [Color(0xFF34343A), Color(0xFF18181B)],
    onThumb: Color(0xFFFFFFFF),
    engraving: Color(0x0E141428),
    shine: Color(0x33FFFFFF),
    reflection: 0,
    edge: Color(0x66FFFFFF),
    ring: Color(0x26FFFFFF),
    pending: Color(0x5C141416),
    done: WalletLook.ink,
  );
}

/// Escala de altura das peças que levam texto.
double walletTextScale(BuildContext context) =>
    SpotLook.systemScale(context).clamp(1.0, PartnerSeatLook.maxTextScale);
