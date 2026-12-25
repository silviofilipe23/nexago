import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Medidas da barra inferior do Focus (dock + pílula da ação principal).
///
/// Ficam aqui, e não no widget, porque a folga das seções sai da mesma conta: a
/// barra flutua sobre o corpo (`extendBody: true`), e um número repetido à mão
/// em cada lista deixaria o último card atrás da pílula na primeira mudança.
abstract final class FocusDockMetrics {
  FocusDockMetrics._();

  /// Altura do dock sem a área segura.
  static const double dockHeight = 72;

  /// Itens do dock, encostados embaixo.
  static const double itemHeight = 48;

  /// Da área segura até a base da pílula: ela morde a borda do dock.
  static const double pillBottom = 52;
  static const double pillHeight = 64;
  static const double pillHeightEmphasized = 68;

  /// Anel preto que recorta a pílula do que estiver atrás.
  static const double pillRing = 6;

  /// Sem home indicator (Android com botões, iPhone SE) os itens não podem
  /// encostar na borda do aparelho.
  static double safeBottom(BuildContext context) =>
      math.max(MediaQuery.viewPaddingOf(context).bottom, 8);
}

/// Folga inferior das seções do Modo Focus: dock, pílula e respiro.
///
/// Conta a pílula sempre, mesmo na seção sem ação: a ação entra e sai com o
/// estado da partida, e uma folga que mudasse junto faria a lista pular.
double focusBottomClearance(BuildContext context) =>
    FocusDockMetrics.safeBottom(context) +
    FocusDockMetrics.pillBottom +
    FocusDockMetrics.pillHeightEmphasized +
    20;
