/// Nomes do bilhete: uma pessoa só aparece com o nome inteiro; mais de uma,
/// pelos primeiros nomes.
library;

const _unknownName = 'Atleta';

/// A partir de quantas pessoas a frase troca os nomes pela conta.
const _countInsteadOfNames = 3;

final _spaces = RegExp(r'\s+');

/// "Nanda" de "Nanda Prado".
String inviteFirstName(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? _unknownName : trimmed.split(_spaces).first;
}

/// Título: "Nanda Prado", "Nanda e Rafa", "Nanda, Rafa e Bia", "Nanda, Rafa
/// e mais 2".
String inviteTicketTitle(List<String> names) {
  return switch (names) {
    [] => _unknownName,
    [final only] => only.trim().isEmpty ? _unknownName : only.trim(),
    _ => inviteNameList(names),
  };
}

/// Como o título, mas sempre com os primeiros nomes.
String inviteNameList(List<String> names) {
  final first = [for (final name in names) inviteFirstName(name)];
  return switch (first) {
    [] => _unknownName,
    [final a] => a,
    [final a, final b] => '$a e $b',
    [final a, final b, final c] => '$a, $b e $c',
    [final a, final b, ...final rest] => '$a, $b e mais ${rest.length}',
  };
}

/// Dentro de uma frase curta: "Nanda", "Nanda e Rafa", "3 pessoas".
String invitePeople(List<String> names) => names.length >= _countInsteadOfNames
    ? '${names.length} pessoas'
    : inviteNameList(names);
