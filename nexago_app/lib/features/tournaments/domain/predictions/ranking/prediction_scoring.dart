/// Quanto vale cada acerto nos palpites. Espelha `MATCH_PICK_POINTS` e
/// `CHAMPION_PICK_POINTS` de `functions/src/tournament-predictions.ts`: quem
/// soma os pontos é o servidor; aqui os números só entram no texto da tela.
library;

/// Pontos por acertar o vencedor de uma partida.
const int kPredictionMatchPickPoints = 1;

/// Bônus por acertar o vencedor da grande final (o campeão).
const int kPredictionChampionBonusPoints = 3;

/// O que a final rende a quem acerta: o ponto da partida mais o bônus.
const int kPredictionChampionTotalPoints =
    kPredictionMatchPickPoints + kPredictionChampionBonusPoints;
