/// Medidas do mosaico do Hub (desenhado em 390 pt de largura).
///
/// CONTRATO: as peças leem daqui; não repetir número solto no widget.
abstract final class HubMosaicMetrics {
  /// Margem lateral da tela e respiro entre as peças.
  static const double screenH = 16;
  static const double gap = 12;

  /// Canto da peça e do bloco interno (faixa de torneios, linhas do menu).
  static const double tileRadius = 24;
  static const double innerRadius = 16;

  /// Recuo do conteúdo dentro da peça.
  static const double tilePadH = 14;
  static const double tilePadTop = 13;

  /// Área de toque do botão "⋯" no canto superior direito de toda peça com
  /// atalhos. O conteúdo da peça deixa esse quadrado livre.
  static const double moreButtonSize = 44;

  /// Torneios e ligas (largura inteira).
  static const double tournamentsHeight = 212;
  static const double tournamentsCompactHeight = 140;

  /// Atletas e Equipes (meia largura). O Ranking ocupa a altura das duas
  /// mais o respiro entre elas.
  static const double smallTileHeight = 108;
  static const double smallTileCompactHeight = 92;

  /// Aulas e treinos e Blog (meia largura).
  static const double mediaTileHeight = 114;
  static const double mediaTileCompactHeight = 102;

  /// Peças abaixo da dobra.
  static const double extraTileHeight = 116;
  static const double raffleTileHeight = 84;
  static const double organizersTileHeight = 64;

  /// Doca (busca + "Mais N"), flutuando acima da barra de abas.
  static const double dockHeight = 48;
  static const double dockGap = 8;
  static const double dockBottomGap = 10;

  /// Menu de atalhos da peça (toque longo ou "⋯").
  static const double shortcutRowHeight = 52;
  static const double shortcutMenuWidth = 264;
  static const double shortcutMenuRadius = 22;
  static const double shortcutMenuGap = 14;

  /// Toque: a peça encolhe sob o dedo e cresce quando se levanta.
  static const double pressedScale = 0.96;
  static const double liftedScale = 1.03;
  static const Duration longPress = Duration(milliseconds: 380);

  /// Altura do Ranking: duas peças pequenas mais o respiro.
  static double rankingHeight(HubMosaicDensity density) =>
      2 * smallHeight(density) + gap;

  static double smallHeight(HubMosaicDensity density) =>
      density == HubMosaicDensity.compact
          ? smallTileCompactHeight
          : smallTileHeight;

  static double mediaHeight(HubMosaicDensity density) =>
      density == HubMosaicDensity.compact
          ? mediaTileCompactHeight
          : mediaTileHeight;

  static double tournamentsTileHeight(HubMosaicDensity density) =>
      density == HubMosaicDensity.compact
          ? tournamentsCompactHeight
          : tournamentsHeight;
}

/// `compact` quando o aviso de cadastro divide a primeira tela com as peças
/// (ou a tela é baixa): as seis peças principais continuam cabendo sem rolar.
enum HubMosaicDensity { regular, compact }
