import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_scene.dart';
import 'wallet_look.dart';

/// Onde cada peça fica.
///
/// O bolso encosta no pé e os cartões ocupam o que sobra. Quando o que sobra
/// não basta (tela baixa, fonte grande), o conteúdo cresce e rola, com a ação
/// ainda fixa embaixo.
@immutable
class WalletPlan {
  const WalletPlan._({
    required this.scale,
    required this.headerTop,
    required this.rowTop,
    required this.rowHeight,
    required this.slotTop,
    required this.stageTop,
    required this.frontY,
    required this.pocketTop,
    required this.pocketBody,
    required this.dockHeight,
    required this.contentHeight,
    required this.isScrollable,
    required this.bottomPadding,
  });

  factory WalletPlan.of({
    required Size size,
    required EdgeInsets safe,
    required double scale,
    required WalletStage stage,
    required bool hasBack,
    required double frontNeed,
    required double pocketBody,
    required bool hasLinks,
    bool isEnteringDocument = false,
  }) {
    final headerTop = safe.top > _tallStatusBar
        ? safe.top - _tuck
        : safe.top + _breath;
    final headerHeight = math.max(_header, _headerText * scale);
    final rowTop = headerTop + headerHeight + _gap;
    final rowHeight = math.max(_row, _rowText * scale);
    final slotTop = rowTop + rowHeight + _gap;
    final stageTop = slotTop + _slotToStage;
    final bottom = safe.bottom > 0 ? safe.bottom + 9 : 12.0;
    final dock =
        WalletLook.buttonHeight +
        (hasLinks ? _linkGap + WalletLook.link : 0) +
        bottom;
    final frontY = isEnteringDocument
        ? versoY
        : _frontY(stage, hasBack: hasBack, scale: scale);
    final least = stageTop + frontY + frontNeed;
    final wished = size.height - dock - pocketBody;
    final pocketTop = math.min(
      math.max(least, wished),
      math.max(least, stageTop + frontY + _tallestFront),
    );
    final content = math.max(size.height, pocketTop + pocketBody + dock);
    return WalletPlan._(
      scale: scale,
      headerTop: headerTop,
      rowTop: rowTop,
      rowHeight: rowHeight,
      slotTop: slotTop,
      stageTop: stageTop,
      frontY: frontY,
      pocketTop: pocketTop,
      pocketBody: pocketBody,
      dockHeight: dock,
      contentHeight: content,
      isScrollable: content > size.height + 0.5,
      bottomPadding: bottom,
    );
  }

  final double scale;
  final double headerTop;
  final double rowTop;
  final double rowHeight;
  final double slotTop;

  /// A borda da fenda: tudo o que passa dela some.
  final double stageTop;

  /// Onde o cartão da frente descansa, a partir de [stageTop].
  final double frontY;
  final double pocketTop;

  /// Do alto do bolso até o botão.
  final double pocketBody;
  final double dockHeight;
  final double contentHeight;
  final bool isScrollable;
  final double bottomPadding;

  double get stageHeight => pocketTop - stageTop;

  /// Quanto do cartão da frente aparece.
  double get frontHeight => stageHeight - frontY;

  /// Onde o botão fica. Numa tela muito alta ele acompanha o bolso, em vez de
  /// grudar no pé.
  double get buttonTop => pocketTop + pocketBody;

  static const double _tallStatusBar = 40;
  static const double _tuck = 3;
  static const double _breath = 8;
  static const double _header = 46;
  static const double _headerText = 38;
  static const double _gap = 8;
  static const double _row = 44;
  static const double _rowText = 40;
  static const double _slotToStage = 18;
  static const double _linkGap = 5;
  static const double _tallestFront = 470;

  static const double backY = 28;
  static const double backScale = 0.93;

  /// O que o cartão de trás mostra acima do da frente.
  static const double _peek = 60;
  static const double _alone = 46;
  static const double versoY = 32;

  static double _frontY(
    WalletStage stage, {
    required bool hasBack,
    required double scale,
  }) => switch (stage) {
    WalletStage.choosing || WalletStage.generating =>
      hasBack ? backY + _peek * math.max(1, scale) : _alone,
    WalletStage.pix || WalletStage.card => versoY,
    _ => 0,
  };
}
