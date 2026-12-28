import 'package:flutter/foundation.dart';

/// As distâncias do bilhete e do que há em volta. Na tela baixa tudo aperta
/// antes de precisar rolar; sem verso, a hora desce e a foto cresce.
@immutable
class ClassTicketMetrics {
  const ClassTicketMetrics._({
    required this.isCompact,
    required this.dateTop,
    required this.hourTop,
    required this.hourSize,
    required this.endTop,
    required this.minArt,
    required this.peopleGap,
    required this.peopleFoot,
    required this.peekHeight,
    required this.bodyFoot,
    required this.stubHeight,
  });

  factory ClassTicketMetrics({
    required double screenHeight,
    required bool hasBack,
  }) {
    if (screenHeight < _compactBelow) {
      return ClassTicketMetrics._(
        isCompact: true,
        dateTop: 12,
        hourTop: 6,
        hourSize: 64,
        endTop: 2,
        minArt: 8,
        peopleGap: 10,
        peopleFoot: hasBack ? 12 : 8,
        peekHeight: 64,
        bodyFoot: hasBack ? 12 : 10,
        stubHeight: 132,
      );
    }
    return ClassTicketMetrics._(
      isCompact: false,
      dateTop: 20,
      hourTop: hasBack ? 12 : 28,
      hourSize: hasBack ? 88 : 90,
      endTop: hasBack ? 4 : 10,
      minArt: 16,
      peopleGap: 14,
      peopleFoot: 16,
      peekHeight: 76,
      bodyFoot: hasBack ? 14 : 12,
      stubHeight: 164,
    );
  }

  static const double _compactBelow = 740;

  final bool isCompact;

  /// Da faixa à data, da data à hora, da hora ao "às 20:30".
  final double dateTop;
  final double hourTop;
  final double hourSize;
  final double endTop;

  /// O mínimo de foto entre a hora do fim e a turma.
  final double minArt;

  /// Da turma ao professor, e dele para baixo.
  final double peopleGap;
  final double peopleFoot;

  final double peekHeight;

  /// Da última peça ao picote.
  final double bodyFoot;
  final double stubHeight;
}
