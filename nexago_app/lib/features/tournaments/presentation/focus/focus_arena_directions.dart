import 'package:url_launcher/url_launcher.dart';

import '../../domain/tournament_detail_model.dart';

/// Abre a rota até a ARENA, não até a quadra: as quadras do torneio são só
/// `{id, name}`, sem posição.
Future<void> openFocusArenaDirections(TournamentDetail tournament) async {
  final query = tournament.locationAddress?.trim().isNotEmpty == true
      ? tournament.locationAddress!.trim()
      : '${tournament.location}, ${tournament.city}';
  final uri = Uri.parse(
    'https://www.google.com/maps/search/?api=1'
    '&query=${Uri.encodeComponent(query)}',
  );
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
