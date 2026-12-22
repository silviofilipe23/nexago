/** Rei/Rainha da Praia: as palavras da tela concordam com o gênero da categoria.
 *  O servidor grava os rótulos de vaga no masculino ("1º classificado / parceiro");
 *  aqui eles são reescritos para a categoria feminina, só na exibição. Compartilhado entre o
 *  painel do organizador e o portal do atleta. Módulo puro. */

export type KobWordGender = 'female' | 'male' | 'mixed' | null | undefined;

export interface KobWords {
  /** "Rainha" ou "Rei". */
  title: string;
  /** "Rainha da Praia" ou "Rei da Praia". */
  fullTitle: string;
  athlete: string;
  athletes: string;
  partner: string;
  finalist: string;
  finalists: string;
  qualified: string;
  qualifiedPlural: string;
  /** "1ª", "2ª"… ou "1º", "2º"… */
  ordinal(position: number): string;
}

const FEMALE: KobWords = {
  title: 'Rainha',
  fullTitle: 'Rainha da Praia',
  athlete: 'atleta',
  athletes: 'atletas',
  partner: 'parceira',
  finalist: 'finalista',
  finalists: 'finalistas',
  qualified: 'classificada',
  qualifiedPlural: 'classificadas',
  ordinal: (position) => `${position}ª`,
};

const MALE: KobWords = {
  title: 'Rei',
  fullTitle: 'Rei da Praia',
  athlete: 'atleta',
  athletes: 'atletas',
  partner: 'parceiro',
  finalist: 'finalista',
  finalists: 'finalistas',
  qualified: 'classificado',
  qualifiedPlural: 'classificados',
  ordinal: (position) => `${position}º`,
};

export function kobWords(gender: KobWordGender): KobWords {
  return gender === 'female' ? FEMALE : MALE;
}

/** Rótulo de vaga do servidor ("1º classificado", "1º do Grupo A", "1º melhor 3º", "2º da 2ª fase",
 *  "parceiro") no gênero da categoria. */
export function kobSlotText(label: string, gender: KobWordGender): string {
  if (gender !== 'female') return label;
  return label
    .replace(/^(\d+)º /, '$1ª ')
    .replace(/ melhor (\d+)º$/, ' melhor $1ª')
    .replace(/classificado\b/, 'classificada')
    .replace(/\bparceiro\b/, 'parceira');
}

/** Lado inteiro de uma vaga no gênero da categoria, curto o bastante para a linha de um jogo:
 *  "1ª e 4ª classificadas", "1ª da 2ª fase e parceira". Nome de atleta passa intacto. */
export function kobSideText(description: string, gender: KobWordGender): string {
  const words = kobWords(gender);
  const parts = description.split(' / ');
  const places = parts.flatMap((part) => part.match(/^(\d+)º classificado$/)?.[1] ?? []);
  if (parts.length > 1 && places.length === parts.length) {
    return `${places.map((place) => words.ordinal(Number(place))).join(' e ')} ${words.qualifiedPlural}`;
  }
  // Na final a segunda pessoa é escolhida pela finalista: não é outra colocação.
  const separator = parts.at(-1) === 'parceiro' ? ' e ' : ' / ';
  return parts.map((part) => kobSlotText(part, gender)).join(separator);
}
