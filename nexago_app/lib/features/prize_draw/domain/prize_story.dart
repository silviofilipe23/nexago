/// O que a arte do story do ganhador escreve — já formatado.
library;

import 'prize_draw.dart';
import 'prize_draw_labels.dart';
import 'prize_draw_results.dart';

/// As duas variações aprovadas: padrão (06) e com foto de fundo (06c).
enum PrizeStoryVariant { standard, photo }

class PrizeStoryData {
  const PrizeStoryData({
    required this.prizeName,
    required this.tournamentName,
    required this.athleteName,
    required this.luckyNumberLabel,
    this.sponsorLabel,
    this.prizeImageUrl,
    this.athletePhotoUrl,
  });

  final String prizeName;
  final String tournamentName;
  final String athleteName;

  /// `047`.
  final String luckyNumberLabel;

  /// O @ do apoiador (do requisito) ou o nome dele; `null` sem apoiador.
  final String? sponsorLabel;
  final String? prizeImageUrl;
  final String? athletePhotoUrl;

  String get initials {
    final parts = athleteName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}

/// O @ do apoiador vem do primeiro requisito que tem @; senão, o nome.
String? storySponsorLabel(Prize prize) {
  for (final requirement in prize.requirements) {
    final handle = requirement.handle;
    if (handle != null && handle.isNotEmpty) {
      return handle.startsWith('@') ? handle : '@$handle';
    }
  }
  return prize.sponsorName;
}

PrizeStoryData prizeStoryDataFrom({
  required MyPrizeWin win,
  required String tournamentName,
}) {
  final award = win.award;
  return PrizeStoryData(
    prizeName: win.prize.name,
    tournamentName: tournamentName.trim(),
    athleteName: award.displayName,
    luckyNumberLabel: formatLuckyNumber(award.luckyNumber),
    sponsorLabel: storySponsorLabel(win.prize),
    prizeImageUrl: win.prize.imageUrl,
    athletePhotoUrl: award.photoUrl,
  );
}
