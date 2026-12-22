import 'kob_category.dart';

/// Rei/Rainha da Praia: as palavras da tela concordam com o gênero da
/// categoria. O servidor grava os rótulos de vaga no masculino
/// ("1º classificado / parceiro"); aqui eles são reescritos para a categoria
/// feminina, só na exibição.
///
/// Espelho de `frontend/shared/king-of-beach/words.ts`: mudou lá, muda aqui.
class KobWords {
  const KobWords._({
    required this.title,
    required this.fullTitle,
    required this.partner,
    required this.qualified,
    required this.qualifiedPlural,
    required this.champion,
    required String ordinalSuffix,
  }) : _ordinalSuffix = ordinalSuffix;

  /// "Rainha" ou "Rei".
  final String title;

  /// "Rainha da Praia" ou "Rei da Praia".
  final String fullTitle;
  final String partner;
  final String qualified;
  final String qualifiedPlural;

  /// "Campeã" ou "Campeão".
  final String champion;
  final String _ordinalSuffix;

  /// "1ª", "2ª"… ou "1º", "2º"…
  String ordinal(int position) => '$position$_ordinalSuffix';

  static const female = KobWords._(
    title: 'Rainha',
    fullTitle: 'Rainha da Praia',
    partner: 'parceira',
    qualified: 'classificada',
    qualifiedPlural: 'classificadas',
    champion: 'Campeã',
    ordinalSuffix: 'ª',
  );

  static const male = KobWords._(
    title: 'Rei',
    fullTitle: 'Rei da Praia',
    partner: 'parceiro',
    qualified: 'classificado',
    qualifiedPlural: 'classificados',
    champion: 'Campeão',
    ordinalSuffix: 'º',
  );

  /// Só a categoria feminina muda as palavras; mista e aberta seguem o
  /// masculino, como o servidor grava.
  static KobWords of({required bool female}) =>
      female ? KobWords.female : KobWords.male;

  bool get isFemale => identical(this, KobWords.female);

  static final _placeLabel = RegExp(r'^\d+º ');
  static final _ordinal = RegExp(r'(\d+)º(?=\s|$)');
  static final _qualifiedWord = RegExp(r'classificado\b');
  static final _partnerWord = RegExp(r'\bparceiro\b');
  static final _qualifiedSlot = RegExp(r'^(\d+)º classificado$');

  /// Rótulo de vaga do servidor ("1º classificado", "1º do Grupo A",
  /// "2º melhor 3º", "2º da 2ª fase", "parceiro") no gênero da categoria.
  String slotText(String label) {
    if (!isFemale) return label;
    final places = _placeLabel.hasMatch(label)
        ? label.replaceAllMapped(_ordinal, (m) => '${m.group(1)}ª')
        : label;
    return places
        .replaceFirst(_qualifiedWord, 'classificada')
        .replaceFirst(_partnerWord, 'parceira');
  }

  /// Quem faz a final, conforme o número de grupos da fase que leva a ela.
  String finalistsSentence({required int decisiveGroups}) {
    if (decisiveGroups <= 1) {
      return isFemale
          ? 'As 2 primeiras fazem a final'
          : 'Os 2 primeiros fazem a final';
    }
    if (decisiveGroups == kobFinalistCount) {
      return isFemale
          ? 'As primeiras colocadas dos dois grupos fazem a final'
          : 'Os primeiros colocados dos dois grupos fazem a final';
    }
    return isFemale
        ? 'As duas melhores entre as primeiras colocadas dos grupos fazem a '
            'final'
        : 'Os dois melhores entre os primeiros colocados dos grupos fazem a '
            'final';
  }

  /// Lado inteiro de uma vaga, curto o bastante para a linha de um jogo:
  /// "1ª e 4ª classificadas", "1ª da 2ª fase e parceira". Nome de atleta passa
  /// intacto.
  String sideText(String description) {
    final parts = description.split(' / ');
    final places = [
      for (final part in parts) _qualifiedSlot.firstMatch(part)?.group(1),
    ].whereType<String>().toList();
    if (parts.length > 1 && places.length == parts.length) {
      final ordinals = places.map((p) => ordinal(int.parse(p))).join(' e ');
      return '$ordinals $qualifiedPlural';
    }
    // Na final a segunda pessoa é escolhida pela finalista: não é outra
    // colocação.
    final separator = parts.last == 'parceiro' ? ' e ' : ' / ';
    return parts.map(slotText).join(separator);
  }
}
