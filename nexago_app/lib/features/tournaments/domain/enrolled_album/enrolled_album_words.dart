/// As palavras do Álbum: mudam com o tamanho da equipe e, na categoria
/// individual, com o gênero dela.
library;

import '../../../../core/search/search_keywords.dart';
import '../tournament_detail_logic.dart';
import '../tournament_discovery_models.dart';

enum _Gender { women, men, any }

class EnrolledAlbumWords {
  const EnrolledAlbumWords._(this.teamSize, this._gender);

  factory EnrolledAlbumWords.of(TournamentCategoryOffer offer) =>
      EnrolledAlbumWords._(offer.rosterSize, _genderOf(offer));

  /// Categoria que não existe mais no torneio: só se sabe o tamanho do elenco.
  const EnrolledAlbumWords.forSize(int teamSize)
    : this._(teamSize, _Gender.any);

  final int teamSize;
  final _Gender _gender;

  bool get isIndividual => teamSize <= 1;
  bool get _isPair => teamSize == 2;
  bool get _isWomen => _gender == _Gender.women;

  String get singular => _pick('atleta', 'dupla', 'equipe');
  String get unitLabel => _pick('Atletas', 'Duplas', 'Equipes');
  String get mineLabel => _pick('Você', 'Sua dupla', 'Sua equipe');
  String get registerLabel => _pick(
    'Fazer minha inscrição',
    'Inscrever minha dupla',
    'Inscrever minha equipe',
  );

  /// Categoria individual não tem perfil de equipe.
  String? get teamProfileLabel =>
      isIndividual ? null : 'Ver perfil da $singular';

  /// "Chamar uma dupla"; na individual, só arrisca o gênero que a categoria
  /// declara.
  String get inviteLabel => switch (_gender) {
    _ when !isIndividual => 'Chamar uma $singular',
    _Gender.women => 'Chamar uma atleta',
    _Gender.men => 'Chamar um atleta',
    _Gender.any => 'Chamar alguém',
  };

  String get nobodyLabel => isIndividual && !_isWomen
      ? 'Nenhum atleta confirmado'
      : 'Nenhuma $singular confirmada';

  /// "Só feminina"; nulo quando a categoria não é de um gênero só.
  String? get onlyGenderLabel => switch (_gender) {
    _Gender.women => 'Só feminina',
    _Gender.men => 'Só masculina',
    _Gender.any => null,
  };

  String? get onlyGenderLine {
    if (_gender == _Gender.any) return null;
    if (isIndividual) {
      return 'Aqui só entram ${_isWomen ? 'mulheres' : 'homens'}';
    }
    return 'Aqui só entram ${singular}s ${_isWomen ? 'femininas' : 'masculinas'}';
  }

  /// "9 duplas", "1 dupla".
  String countOf(int count) => '$count ${_unitFor(count)}';

  /// "9 de 12 duplas": a unidade acompanha a capacidade.
  String countOfTotal(int count, int total) =>
      '$count de $total ${_unitFor(total)}';

  String _unitFor(int count) => count == 1 ? singular : '${singular}s';

  String _pick(String solo, String pair, String team) =>
      isIndividual ? solo : (_isPair ? pair : team);
}

_Gender _genderOf(TournamentCategoryOffer offer) {
  // Equipe grava a composição exata; o `genderType` dela pode ser só legado.
  if (offer.isTeamCategory && !offer.genderFree) {
    if (offer.genderCompositionMen == 0) return _Gender.women;
    if (offer.genderCompositionWomen == 0) return _Gender.men;
  }
  return switch (tournamentCategoryGenderTag(offer)) {
    'FEMININO' => _Gender.women,
    'MASCULINO' => _Gender.men,
    _ => _Gender.any,
  };
}

/// Texto para comparar e ordenar: sem acento, caixa nem pontuação, com um
/// espaço entre as palavras.
String foldAlbumText(String raw) => raw
    .split(RegExp(r'\s+'))
    .map(normalizeSearchTerm)
    .where((word) => word.isNotEmpty)
    .join(' ');
