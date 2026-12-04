/// O que já saiu no sorteio: prêmios do atleta e o andamento ao vivo.
library;

import 'prize_draw.dart';
import 'prize_draw_entry.dart';

/// Um prêmio do atleta com o award do doc público e o código da entrada.
class MyPrizeWin {
  const MyPrizeWin({
    required this.prize,
    required this.award,
    required this.pickupCode,
  });

  final Prize prize;
  final PrizeAward award;
  final String pickupCode;

  /// Tela 05: o prêmio segue valendo.
  bool get isStanding => award.status.holdsUnit;
}

/// Prêmios do atleta, do mais recente ao mais antigo. Win sem award no doc
/// (doc atrasado em relação à entrada) fica de fora até o award chegar.
List<MyPrizeWin> myPrizeWins(PrizeDraw draw, PrizeDrawEntry? entry) {
  if (entry == null) return const [];
  final wins = <MyPrizeWin>[];
  for (final win in entry.wins) {
    final prize = draw.prizeById(win.prizeId);
    final award = prize?.awardAt(win.awardIndex);
    if (prize == null || award == null || award.uid != entry.uid) continue;
    wins.add(
        MyPrizeWin(prize: prize, award: award, pickupCode: win.pickupCode));
  }
  wins.sort(
    (a, b) => _timeOf(b.award).compareTo(_timeOf(a.award)),
  );
  return List.unmodifiable(wins);
}

/// O prêmio que abre a tela "Você ganhou!" (o mais recente que vale).
MyPrizeWin? standingWin(PrizeDraw draw, PrizeDrawEntry? entry) {
  for (final win in myPrizeWins(draw, entry)) {
    if (win.isStanding) return win;
  }
  return null;
}

/// Um award sorteado com o brinde dele, para "Já sorteados".
class DrawnAward {
  const DrawnAward({required this.prize, required this.award});

  final Prize prize;
  final PrizeAward award;
}

/// Todos os awards, do mais recente ao mais antigo.
List<DrawnAward> drawnAwards(PrizeDraw draw) {
  final all = [
    for (final prize in draw.publishedPrizes)
      for (final award in prize.awards) DrawnAward(prize: prize, award: award),
  ]..sort((a, b) => _timeOf(b.award).compareTo(_timeOf(a.award)));
  return List.unmodifiable(all);
}

/// Brinde em sorteio agora: o do último award, enquanto ainda tem unidade;
/// senão o primeiro publicado com unidade sobrando. `null` fora do ao vivo.
Prize? currentLivePrize(PrizeDraw draw) {
  if (draw.status != PrizeDrawStatus.live) return null;
  final history = drawnAwards(draw);
  if (history.isNotEmpty && history.first.prize.remainingUnits > 0) {
    return history.first.prize;
  }
  for (final prize in draw.publishedPrizes) {
    if (prize.remainingUnits > 0) return prize;
  }
  return null;
}

/// Posição (1-based) do brinde entre os publicados: "brinde 2 de 4".
int livePrizePosition(PrizeDraw draw, Prize prize) =>
    draw.publishedPrizes.indexWhere((p) => p.id == prize.id) + 1;

int _timeOf(PrizeAward award) => award.drawnAt?.millisecondsSinceEpoch ?? 0;
