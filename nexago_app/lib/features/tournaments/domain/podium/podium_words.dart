import '../kob/kob_words.dart';
import '../tournament_detail_logic.dart';
import '../tournament_discovery_models.dart';

const _feminineTag = 'FEMININO';
const _masculineTag = 'MASCULINO';

/// As palavras do pódio, concordando com a categoria: gênero, singular na
/// individual e a unidade de quem disputa.
///
/// Mista, livre e aberta usam o masculino plural ("Campeões"). A frase em
/// segunda pessoa não: "Você foi campeão" chutaria o gênero de quem lê, então
/// lá ela vira "Você ficou em 1º".
class PodiumWords {
  PodiumWords(this.offer) : _genderTag = tournamentCategoryGenderTag(offer);

  final TournamentCategoryOffer offer;
  final String _genderTag;

  /// Cada degrau é um atleta.
  bool get isIndividual => offer.isKingOfBeach || offer.isIndividualCategory;

  bool get _isFemale => _genderTag == _feminineTag;
  bool get _knowsViewerGender => _isFemale || _genderTag == _masculineTag;

  String get _champion => KobWords.of(female: _isFemale).champion;
  String get _champions => _isFemale ? 'Campeãs' : 'Campeões';
  String get partner => KobWords.of(female: _isFemale).partner;

  /// "Campeãs", "Vice-campeão", "3º lugar".
  String title(int place) => switch (place) {
    1 => isIndividual ? _champion : _champions,
    2 => 'Vice-${(isIndividual ? _champion : _champions).toLowerCase()}',
    _ => '$placeº lugar',
  };

  /// "Você foi vice-campeã", "Você ficou em 3º".
  String viewerTitle(int place) => _knowsViewerGender && place <= 2
      ? 'Você foi ${place == 1 ? '' : 'vice-'}${_champion.toLowerCase()}'
      : 'Você ficou em $placeº';

  /// "12 duplas", "1 atleta"; vazio sem contagem.
  String entriesLabel(int count) =>
      count <= 0 ? '' : '$count ${count == 1 ? _unit : '${_unit}s'}';

  /// "Duas duplas na final", "Dois trios na final". Atleta concorda com a
  /// categoria.
  String get finalistsTitle {
    final isFeminine = isIndividual ? _isFemale : _unit != 'trio';
    return '${isFeminine ? 'Duas' : 'Dois'} ${_unit}s na final';
  }

  /// "1º entre 12 duplas". No 3º o título já diz a colocação.
  String placeAmong(int place, int count, {required bool titleHasPlace}) {
    final entries = entriesLabel(count);
    if (entries.isEmpty) return titleHasPlace ? '' : '$placeº lugar';
    return titleHasPlace ? 'Entre $entries' : '$placeº entre $entries';
  }

  String get _unit {
    if (isIndividual) return 'atleta';
    return offer.teamSize == 3 ? 'trio' : offer.unitSingular;
  }

  /// Rótulo de quem não tem nome para mostrar.
  String get unnamed => isIndividual
      ? 'Atleta sem nome'
      : (offer.isTeamCategory ? 'Equipe sem nome' : 'Dupla sem nome');

  String get profileLabel =>
      offer.isTeamCategory ? 'Perfil da equipe' : 'Perfil da dupla';
}
