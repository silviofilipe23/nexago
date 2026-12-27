/// Medidas do cabeçalho e das listas do hub. As alturas do topo contam a
/// partir do fim da área segura.
abstract final class HubMetrics {
  /// Margem lateral no telefone.
  static const double side = 14;

  /// Alvo de toque dos controles de vidro.
  static const double control = 44;

  static const double barTop = 12;
  static const double titleTop = 62;
  static const double tabsTop = 117;
  static const double tabsHeight = 48;

  /// Onde começa o conteúdo, com o cabeçalho aberto.
  static const double contentTop = 179;

  // Título: grande embaixo do voltar, pela metade ao lado dele.
  static const double titleLeft = 18;
  static const double titleHeight = 46;
  static const double titleSize = 38;
  static const double titleShift = 52;
  static const double titleRise = 51;
  static const double titleShrink = 0.5;

  /// O título sai de baixo do voltar antes de subir até ele.
  static const double titleShiftRate = 2.1;

  /// Rolagem que condensa o cabeçalho; o controle sobe o mesmo tanto.
  static const double collapse = 53;

  /// Rolagem, já condensado, até o véu de baixo do controle fechar.
  static const double fadeRange = 36;

  /// Onde o "próximo" deixa o topo do bilhete: abaixo do controle condensado
  /// e fora do véu.
  static const double landingTop = 149;

  /// Rolagem menor que esta não vale condensar o cabeçalho.
  static const double minLandingScroll = 60;

  static const double ticketGap = 12;
  static const double endGap = 46;
  static const double bottomFade = 36;
  static const double maxTextScale = 1.3;
  static const int skeletons = 3;
}
