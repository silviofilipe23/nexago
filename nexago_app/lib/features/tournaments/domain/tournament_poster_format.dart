/// Frases miúdas do Pôster, sobre os formatadores que o app já tem.
library;

import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_models.dart';
import 'discovery_spotlight_tournament.dart';
import 'tournament_detail_logic.dart';
import 'tournament_discovery_models.dart';
import 'tournament_match_card_view_model.dart';
import 'tournament_poster_models.dart';

/// A partir daqui a barra de vagas fica amarela (contrato do Pôster; a lista
/// do Palco usa 75%).
const double _almostFullFill = 0.9;

/// "R$ 1.500", com centavos só quando existem.
String posterMoney(double value) =>
    spotlightPriceLabel(value, prefix: '').trim();

/// "Bia Rocha / Lu Prado" → "Bia Rocha e Lu Prado".
String posterTeamName(String displayName) => joinWithAnd([
  for (final name in displayName.split(' / '))
    if (name.trim().isNotEmpty) name.trim(),
]);

SpotlightTone posterFillTone({required int enrolled, required int total}) {
  if (total <= 0) return SpotlightTone.win;
  if (enrolled >= total) return SpotlightTone.muted;
  return enrolled / total >= _almostFullFill
      ? SpotlightTone.pending
      : SpotlightTone.win;
}

/// "Grupos + mata-mata": o nome do formato, encurtado para caber na linha.
String posterFormatName(TournamentCategoryOffer offer) =>
    tournamentCategoryFormatName(offer)
        .replaceFirst('Fase de Grupos', 'Grupos')
        .replaceFirst('+ Mata-mata', '+ mata-mata');

List<PosterAvatar> posterAvatars(
  Iterable<TournamentMatchCardPlayerViewModel> players,
) => [
  for (final player in players)
    PosterAvatar(initials: player.initials, photoUrl: player.avatarUrl),
];
