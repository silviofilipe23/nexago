import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/ranking/domain/ranking_display_helpers.dart';
import 'package:nexago_app/features/tournaments/domain/team_discover_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_avatar.dart';

/// Descrição de sempre do destino: carregando, erro ou nenhuma equipe.
const String hubMosaicTeamsDescription = 'Equipes perto de você';

const int hubMosaicTeamsShown = 2;

/// Uma equipe na peça: os rostos e a legenda (o esporte).
class HubMosaicTeamView {
  const HubMosaicTeamView({
    required this.name,
    required this.caption,
    required this.people,
  });

  factory HubMosaicTeamView.from(TeamDiscoverEntry entry) {
    final sport = entry.primarySportLabel;
    final name = entry.displayName;
    return HubMosaicTeamView(
      name: name,
      // Sem esporte no perfil o modelo devolve um traço: vale mais o nome.
      caption: sport == _noSport ? name : sport,
      people: List.unmodifiable([
        _person(entry.player1, entry.player1Initials, entry.team.player1Id),
        if (!entry.isLookingForPartner)
          _person(entry.player2, entry.player2Initials, entry.team.player2Id),
      ]),
    );
  }

  static const String _noSport = '—';

  final String name;
  final String caption;
  final List<HubMosaicPerson> people;

  /// "Saque e Areia, Vôlei de praia".
  String get spoken => caption == name ? name : '$name, $caption';

  static HubMosaicPerson _person(
    AthleteProfile? profile,
    String initials,
    String playerId,
  ) =>
      HubMosaicPerson(
        initials: initials,
        color: rankingAvatarColor(playerId),
        imageUrl: profile?.avatarUrl,
      );
}

/// As equipes da prévia que cabem na peça. Fica de fora a que veio sem o
/// perfil de ninguém: seria um par de interrogações.
List<HubMosaicTeamView> hubMosaicTeamViews(List<TeamDiscoverEntry>? preview) =>
    List.unmodifiable(
      (preview ?? const <TeamDiscoverEntry>[])
          .where((e) => e.player1 != null || e.player2 != null)
          .take(hubMosaicTeamsShown)
          .map(HubMosaicTeamView.from),
    );

String hubMosaicTeamsSemanticsLabel(List<HubMosaicTeamView> teams) =>
    teams.isEmpty
        ? 'Equipes. $hubMosaicTeamsDescription'
        : 'Equipes. ${teams.map((t) => t.spoken).join('; ')}';
