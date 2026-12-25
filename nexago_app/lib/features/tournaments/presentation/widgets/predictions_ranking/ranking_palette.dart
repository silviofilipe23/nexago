import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Cores de um degrau do pódio dos palpites.
@immutable
class RankingMedalTones {
  const RankingMedalTones({
    required this.metal,
    required this.ink,
    required this.top,
    required this.face,
  });

  /// O metal cru: anel do avatar e a posição na faixa encolhida.
  final Color metal;

  /// Tinta dos números e palavras sobre a face do degrau.
  final Color ink;

  /// Tampo do bloco, mais claro que a face.
  final Color top;

  /// Gradiente vertical da face: de cima para a base.
  final (Color, Color) face;
}

/// Cores da seção Ranking dos palpites (visual "Pódio vivo").
///
/// A tela de Palpites vive sempre sobre a foto escura, nos dois temas: por
/// isso a paleta é fixa e a seção é desenhada dentro do tema escuro.
abstract final class RankingPalette {
  static const Color ground = AppColors.canvas;

  /// Folha da classificação.
  static const Color sheet = AppColors.surfaceRaised;

  /// Folhas que sobem por cima (pessoa, como pontuar) e discos de avatar.
  static const Color raised = AppColors.surfaceSheet;

  /// Pílulas e botões redondos sobre a folha.
  static const Color pill = Color(0xFF2A2A30);

  /// Linha de quem olha e a cápsula presa acima da ação.
  static const Color viewerRow = Color(0xFF2F2F36);

  /// Recorte selecionado e etiqueta da outra pessoa na comparação.
  static const Color tag = Color(0xFF3A3A41);

  /// Fundo do seletor de recortes da comparação.
  static const Color well = AppColors.surfaceCard;

  /// Clarão da linha de quem olha, logo depois de a tela rolar até ela.
  static const Color flash = Color(0xFF4A4A54);

  static const Color ink = AppColors.onSurface;

  /// Segundas linhas: mais claro que o `onSurfaceMuted`.
  static const Color softInk = Color(0xFFC2C2CA);

  /// Segundas linhas sobre [viewerRow].
  static const Color viewerSoftInk = Color(0xFFE2E2E8);
  static const Color mutedInk = AppColors.onSurfaceMuted;

  static const Color hairline = Color(0x1AFFFFFF);
  static const Color discOutline = Color(0x24FFFFFF);
  static const Color handle = Color(0x47FFFFFF);

  /// Botões de vidro do topo, sobre o palco.
  static const Color glass = Color(0x7A020203);
  static const Color glassOutline = Color(0x33FFFFFF);

  /// Véu atrás das folhas.
  static const Color scrim = Color(0xA3000000);

  static const Color up = AppColors.win;
  static const Color down = Color(0xFFFF6B6B);
  static const Color live = AppColors.pending;

  /// A única cor da marca na seção: a ação do polegar.
  static const Color action = AppColors.brand;
  static const Color onAction = AppColors.black;

  /// Etiqueta "você" e botão do pé das folhas: o contraste do tema escuro.
  static const Color contrast = AppColors.onSurface;
  static const Color onContrast = AppColors.canvas;

  static const List<RankingMedalTones> _medals = [
    RankingMedalTones(
      metal: Color(0xFFE3B341),
      ink: AppColors.canvas,
      top: Color(0xFFF8E0A0),
      face: (Color(0xFFF0C252), Color(0xFFB5852A)),
    ),
    RankingMedalTones(
      metal: Color(0xFFB8C0CC),
      ink: AppColors.white,
      top: Color(0xFFA3ACB9),
      face: (Color(0xFF626A77), Color(0xFF343A43)),
    ),
    // Bronze terroso, longe do laranja da marca.
    RankingMedalTones(
      metal: Color(0xFFB08D6E),
      ink: AppColors.white,
      top: Color(0xFF937761),
      face: (Color(0xFF66503F), Color(0xFF352A22)),
    ),
  ];

  /// Cores do degrau de [place] (1, 2 ou 3).
  static RankingMedalTones medal(int place) => _medals[place.clamp(1, 3) - 1];

  /// Degrau ainda sem dono.
  static const Color vacantTop = Color(0xFF4A4A53);
  static const (Color, Color) vacantFace = (
    Color(0xFF2A2A30),
    Color(0xFF101012),
  );
  static const Color vacantInk = AppColors.onSurfaceMuted;
  static const Color vacantRing = Color(0x70FFFFFF);

  /// Fio de luz na quina entre o tampo e a face.
  static const Color edge = Color(0x47FFFFFF);

  /// Facho de luz atrás do 1º, já com a transparência.
  static const Color beam = Color(0x57F8E0A0);
  static const Color vacantBeam = Color(0x33FFFFFF);
}
