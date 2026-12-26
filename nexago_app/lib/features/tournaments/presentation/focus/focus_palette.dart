import 'package:flutter/painting.dart';

/// Tons do visual "Passe" que não existem em `AppColors`.
///
/// O Focus é sempre escuro, nos dois temas do app: é lido na areia, com o
/// brilho no máximo, e a cor carrega sentido (laranja é você, branco é agir).
/// Por isso os widgets dele leem `AppColors` e esta paleta direto, sem passar
/// por `context.themeColors`.
abstract final class FocusPalette {
  FocusPalette._();

  /// Aba do baralho colada no passe; as mais distantes usam `surfaceSheet`.
  static const Color deckNear = Color(0xFF232328);

  /// Trilho vazio da barra do dia.
  static const Color track = Color(0xFF34343B);
  static const Color divider = Color(0xFF2A2A31);

  /// Tracejado do picote e da borda dos passes bloqueados.
  static const Color dash = Color(0xFF4A4A54);

  /// Derrota: o vermelho cru é do "ao vivo" e da chamada. Um jogo perdido não
  /// pode gritar igual a uma quadra esperando.
  static const Color lossTrack = Color(0xFFC4574F);
  static const Color lossText = Color(0xFFFF8A80);
  static const Color liveText = Color(0xFFFF6961);

  /// Fundo da faixa "Check-in liberado".
  static const Color winSurface = Color(0xFF12301F);

  /// Segundo avatar da dupla do atleta (o primeiro é `onSurface`).
  static const Color avatarMate = Color(0xFFC9C9D1);

  /// Fundo do meio-cartão "PERDE" (o par do [winSurface]).
  static const Color lossSurface = Color(0xFF2B1413);

  /// Avatares das duplas que não são a do atleta nem a próxima adversária.
  static const Color avatarNeutral = Color(0xFF3A3A42);
  static const Color avatarNeutralMate = Color(0xFF2A2A31);

  /// Quadra com câmera no ar (Arena): o cartão e o botão redondo sobre ele.
  static const Color cameraSurface = Color(0xFF35110E);
  static const Color cameraRaised = Color(0xFF54201B);
}
