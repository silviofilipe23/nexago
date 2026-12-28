import 'package:nexago_app/features/athlete/domain/athlete_discover_models.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';

/// Descrição de sempre do destino: carregando, erro ou ninguém para mostrar.
const String hubMosaicAthletesDescription = 'Encontre jogadores da comunidade';

/// Com os avatares na peça sobra uma linha só.
const String hubMosaicAthletesShortDescription = 'Encontre jogadores';

const int hubMosaicAthletesShown = 5;

/// O que a peça de Atletas mostra da prévia do Hub.
class HubMosaicAthletesView {
  const HubMosaicAthletesView({required this.shown, required this.onlineCount});

  factory HubMosaicAthletesView.from(List<CompeteHubAthletePreview>? preview) {
    final athletes = preview ?? const <CompeteHubAthletePreview>[];
    // Online primeiro: o ponto verde tem de aparecer junto da contagem.
    final ordered = [
      ...athletes.where((a) => a.isOnline),
      ...athletes.where((a) => !a.isOnline),
    ];
    return HubMosaicAthletesView(
      shown: List.unmodifiable(ordered.take(hubMosaicAthletesShown)),
      onlineCount: athletes.where((a) => a.isOnline).length,
    );
  }

  final List<CompeteHubAthletePreview> shown;
  final int onlineCount;

  bool get isEmpty => shown.isEmpty;

  String get semanticsLabel => onlineCount > 0
      ? 'Atletas. $onlineCount online agora'
      : 'Atletas. $hubMosaicAthletesDescription';
}

/// Filtro "Do meu nível" da tela de descoberta, ou `null` para quem não tem
/// nível definido (a tela não teria o que comparar).
AthleteDiscoverFilters? hubMosaicSameLevelFilters(AthleteProfile? viewer) {
  if (viewer == null) return null;
  final sportId = viewer.primarySportFirestoreId ?? '';
  final sportLevel = viewer.levelsBySportFirestore[sportId] ??
      viewer.levelsBySportFirestore[sportId.toUpperCase()] ??
      '';
  if (sportLevel.trim().isEmpty && viewer.level.trim().isEmpty) return null;
  return AthleteDiscoverFilters(levels: {resolveAthleteLevelLabel(viewer)});
}
