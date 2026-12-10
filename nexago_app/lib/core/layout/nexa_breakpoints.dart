import 'package:flutter/widgets.dart';

/// Classe de tamanho da janela, pelas faixas de largura do Material 3.
///
/// Decide pela LARGURA DA JANELA, nunca por "é tablet": no iPad o app roda em
/// Split View e, no iPadOS 26, em janela de qualquer tamanho — um iPad pode
/// estar com 320 de largura, e um celular deitado com 930.
enum NexaWindowClass {
  /// Celular em retrato; iPad em Slide Over ou Split View estreito.
  compact,

  /// iPad mini/11" em retrato; Split View largo.
  medium,

  /// iPad em paisagem; tablets grandes.
  expanded;

  static NexaWindowClass fromWidth(double width) {
    if (width >= NexaBreakpoints.expanded) return NexaWindowClass.expanded;
    if (width >= NexaBreakpoints.medium) return NexaWindowClass.medium;
    return NexaWindowClass.compact;
  }

  bool get isCompact => this == NexaWindowClass.compact;
}

/// Pontos de quebra e larguras de referência do layout adaptativo.
abstract final class NexaBreakpoints {
  /// A partir daqui a janela é [NexaWindowClass.medium].
  static const double medium = 600;

  /// A partir daqui a janela é [NexaWindowClass.expanded].
  static const double expanded = 840;

  /// Altura mínima para a barra lateral. Abaixo disso (celular deitado) as
  /// abas não cabem empilhadas e a barra inferior continua.
  static const double navigationRailMinHeight = 480;

  /// Largura máxima de leitura: formulários e listas de texto não ficam
  /// agradáveis esticados nos 1.366 de um iPad 13" deitado.
  static const double readableContentWidth = 720;

  /// Barra lateral no lugar da inferior: janela larga e alta o bastante.
  static bool usesNavigationRail(Size window) =>
      window.width >= medium && window.height >= navigationRailMinHeight;
}

extension NexaWindowClassContext on BuildContext {
  /// Classe da janela atual (reconstrói só quando o tamanho muda).
  NexaWindowClass get windowClass =>
      NexaWindowClass.fromWidth(MediaQuery.sizeOf(this).width);
}
