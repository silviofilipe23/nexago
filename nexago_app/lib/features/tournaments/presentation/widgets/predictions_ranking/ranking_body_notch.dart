import 'package:flutter/widgets.dart';

import 'ranking_metrics.dart';

/// Recorta do palco o alto arredondado da folha, que passa por baixo dele: os
/// cantos da folha mostram o palco, e o toque no miolo chega à folha.
class RankingSheetNotchClipper extends CustomClipper<Path> {
  const RankingSheetNotchClipper();

  @override
  Path getClip(Size size) {
    const corner = RankingMetrics.sheetCorner;
    final sheet = RRect.fromLTRBAndCorners(
      0,
      size.height - corner,
      size.width,
      // Passa da base: só os cantos de cima entram no recorte.
      size.height + corner,
      topLeft: const Radius.circular(corner),
      topRight: const Radius.circular(corner),
    );
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTRB(0, 0, size.width, size.height + corner))
      ..addRRect(sheet);
  }

  @override
  bool shouldReclip(RankingSheetNotchClipper oldClipper) => false;
}

/// A folha: do alto dela para baixo, com os cantos arredondados. O palco é
/// transparente (a foto é da tela), então sem isto as linhas que já rolaram
/// apareceriam por trás dele.
class RankingSheetClipper extends CustomClipper<RRect> {
  const RankingSheetClipper({required Listenable scroll, required this.top})
    : super(reclip: scroll);

  /// Alto da folha para a rolagem do momento.
  final ValueGetter<double> top;

  @override
  RRect getClip(Size size) => RRect.fromLTRBAndCorners(
    0,
    top(),
    size.width,
    size.height,
    topLeft: const Radius.circular(RankingMetrics.sheetCorner),
    topRight: const Radius.circular(RankingMetrics.sheetCorner),
  );

  @override
  bool shouldReclip(RankingSheetClipper oldClipper) => true;
}
