import 'dart:ui';

/// Como uma arte de capa entra no palco.
///
/// As artes são 3:2 com a metade esquerda quase preta e a ação na direita; o
/// palco usa só a direita, e o nome da equipe passa por cima do céu.
class TeamCoverFraming {
  const TeamCoverFraming({
    this.anchor = _defaultAnchor,
    this.cutouts = const [],
  });

  static const _defaultAnchor = Offset(0.4297, 0.25);

  /// Proporção de todas as artes de capa.
  static const double aspectRatio = 3 / 2;

  /// Ponto da arte (0–1) que fica na borda esquerda da tela, na altura do meio
  /// do nome.
  final Offset anchor;

  /// Contornos (0–1 da arte) do que passa NA FRENTE do nome. Vazio: o nome
  /// fica na frente de tudo.
  final List<List<Offset>> cutouts;

  /// Arte sem entrada no catálogo usa o enquadramento padrão, sem recorte: um
  /// contorno errado cortaria letras no ar.
  static TeamCoverFraming of(String? asset) =>
      _byAsset[asset] ?? const TeamCoverFraming();

  /// Artes com recorte — usado em teste para travar o catálogo.
  static Iterable<String> get assetsWithCutout => _byAsset.keys;

  static const Map<String, TeamCoverFraming> _byAsset = {
    'assets/images/team_covers/volei_praia_dupla.webp': TeamCoverFraming(
      // O atleta que salta, do braço ao ombro, e a bola.
      cutouts: [
        [
          Offset(0.7272, 0.3203),
          Offset(0.6732, 0.3203),
          Offset(0.6680, 0.3135),
          Offset(0.6680, 0.3086),
          Offset(0.6654, 0.3057),
          Offset(0.6680, 0.2979),
          Offset(0.6654, 0.2949),
          Offset(0.6680, 0.2949),
          Offset(0.6693, 0.2930),
          Offset(0.6693, 0.2900),
          Offset(0.6745, 0.2812),
          Offset(0.6810, 0.2793),
          Offset(0.6895, 0.2715),
          Offset(0.6921, 0.2734),
          Offset(0.6953, 0.2734),
          Offset(0.6966, 0.2773),
          Offset(0.6940, 0.2832),
          Offset(0.6992, 0.2910),
          Offset(0.6992, 0.2959),
          Offset(0.7044, 0.3018),
          Offset(0.7044, 0.3096),
          Offset(0.7070, 0.3125),
          Offset(0.7135, 0.3027),
          Offset(0.7240, 0.2939),
          Offset(0.7266, 0.2861),
          Offset(0.7331, 0.2773),
          Offset(0.7370, 0.2627),
          Offset(0.7487, 0.2422),
          Offset(0.7526, 0.2334),
          Offset(0.7513, 0.2314),
          Offset(0.7533, 0.2324),
          Offset(0.7565, 0.2275),
          Offset(0.7591, 0.2197),
          Offset(0.7624, 0.2148),
          Offset(0.7650, 0.2168),
          Offset(0.7689, 0.2109),
          Offset(0.7682, 0.2139),
          Offset(0.7702, 0.2168),
          Offset(0.7721, 0.2158),
          Offset(0.7708, 0.2188),
          Offset(0.7734, 0.2217),
          Offset(0.7669, 0.2246),
          Offset(0.7630, 0.2354),
          Offset(0.7695, 0.2402),
          Offset(0.7650, 0.2402),
          Offset(0.7598, 0.2441),
          Offset(0.7578, 0.2422),
          Offset(0.7565, 0.2451),
          Offset(0.7526, 0.2666),
          Offset(0.7500, 0.2764),
          Offset(0.7422, 0.2881),
          Offset(0.7357, 0.3086),
        ],
        [
          Offset(0.8281, 0.2246),
          Offset(0.8197, 0.2246),
          Offset(0.8151, 0.2227),
          Offset(0.8099, 0.2129),
          Offset(0.8073, 0.2051),
          Offset(0.8073, 0.1943),
          Offset(0.8112, 0.1846),
          Offset(0.8151, 0.1777),
          Offset(0.8210, 0.1738),
          Offset(0.8281, 0.1738),
          Offset(0.8359, 0.1797),
          Offset(0.8411, 0.1943),
          Offset(0.8411, 0.2051),
          Offset(0.8385, 0.2158),
          Offset(0.8353, 0.2207),
        ],
      ],
    ),
    'assets/images/team_covers/volei_praia_quarteto.webp': TeamCoverFraming(
      anchor: Offset(0.4219, 0.2344),
      // Os dois no bloqueio, do cabelo às mãos, e a bola.
      cutouts: [
        [
          Offset(0.7155, 0.2910),
          Offset(0.6940, 0.2910),
          Offset(0.7031, 0.2803),
          Offset(0.7057, 0.2676),
          Offset(0.7122, 0.2539),
          Offset(0.7161, 0.2383),
          Offset(0.7279, 0.2197),
          Offset(0.7344, 0.2021),
          Offset(0.7370, 0.1924),
          Offset(0.7344, 0.1787),
          Offset(0.7376, 0.1836),
          Offset(0.7396, 0.1816),
          Offset(0.7402, 0.1680),
          Offset(0.7409, 0.1729),
          Offset(0.7422, 0.1758),
          Offset(0.7448, 0.1689),
          Offset(0.7435, 0.1768),
          Offset(0.7454, 0.1797),
          Offset(0.7493, 0.1699),
          Offset(0.7500, 0.1729),
          Offset(0.7461, 0.1826),
          Offset(0.7461, 0.1895),
          Offset(0.7487, 0.1934),
          Offset(0.7533, 0.1895),
          Offset(0.7539, 0.1914),
          Offset(0.7396, 0.2080),
          Offset(0.7318, 0.2383),
          Offset(0.7201, 0.2676),
        ],
        [
          Offset(0.7799, 0.2910),
          Offset(0.7669, 0.2910),
          Offset(0.7682, 0.2734),
          Offset(0.7708, 0.2646),
          Offset(0.7708, 0.2441),
          Offset(0.7760, 0.2217),
          Offset(0.7760, 0.2109),
          Offset(0.7741, 0.2090),
          Offset(0.7728, 0.2090),
          Offset(0.7617, 0.2256),
          Offset(0.7578, 0.2412),
          Offset(0.7552, 0.2617),
          Offset(0.7552, 0.2275),
          Offset(0.7578, 0.2197),
          Offset(0.7591, 0.2090),
          Offset(0.7552, 0.1982),
          Offset(0.7591, 0.2031),
          Offset(0.7604, 0.2012),
          Offset(0.7604, 0.1885),
          Offset(0.7624, 0.1953),
          Offset(0.7643, 0.1934),
          Offset(0.7650, 0.1836),
          Offset(0.7669, 0.1855),
          Offset(0.7643, 0.1943),
          Offset(0.7663, 0.1973),
          Offset(0.7695, 0.1895),
          Offset(0.7682, 0.1855),
          Offset(0.7695, 0.1836),
          Offset(0.7741, 0.1855),
          Offset(0.7760, 0.1836),
          Offset(0.7760, 0.1729),
          Offset(0.7734, 0.1592),
          Offset(0.7747, 0.1602),
          Offset(0.7760, 0.1689),
          Offset(0.7780, 0.1719),
          Offset(0.7799, 0.1670),
          Offset(0.7799, 0.1543),
          Offset(0.7812, 0.1523),
          Offset(0.7812, 0.1650),
          Offset(0.7832, 0.1680),
          Offset(0.7865, 0.1582),
          Offset(0.7852, 0.1729),
          Offset(0.7865, 0.1758),
          Offset(0.7878, 0.1748),
          Offset(0.7878, 0.1787),
          Offset(0.7839, 0.1992),
          Offset(0.7839, 0.2441),
        ],
        [
          Offset(0.8047, 0.1934),
          Offset(0.8008, 0.1934),
          Offset(0.7943, 0.1895),
          Offset(0.7891, 0.1777),
          Offset(0.7891, 0.1670),
          Offset(0.7917, 0.1592),
          Offset(0.7956, 0.1543),
          Offset(0.8034, 0.1504),
          Offset(0.8132, 0.1543),
          Offset(0.8151, 0.1582),
          Offset(0.8177, 0.1680),
          Offset(0.8177, 0.1797),
          Offset(0.8151, 0.1855),
          Offset(0.8132, 0.1895),
        ],
      ],
    ),
  };
}
