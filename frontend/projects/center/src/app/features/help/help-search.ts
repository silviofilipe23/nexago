import type { HelpSection, HelpTopic } from './help-content';

/** Resultado da busca: a seção e os tópicos dela que batem com a consulta. */
export interface HelpHit {
  section: HelpSection;
  topics: readonly HelpTopic[];
  score: number;
}

/** Trecho de texto para o template destacar sem `innerHTML`. */
export interface HighlightPart {
  text: string;
  match: boolean;
}

const SECTION_TITLE_WEIGHT = 10;
const TOPIC_TITLE_WEIGHT = 4;
const TOPIC_BODY_WEIGHT = 1;

/** Tira acento de um caractere e põe em minúscula ("Á" → "a"). */
function foldChar(ch: string): string {
  return ch.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase();
}

/** Minúsculas, sem acento e com espaços colapsados — a forma em que a busca compara. */
export function normalizeText(text: string): string {
  return Array.from(text, foldChar).join('').replace(/\s+/g, ' ').trim();
}

/** Palavras da consulta, já normalizadas. */
export function queryTokens(query: string): string[] {
  const normalized = normalizeText(query);
  return normalized ? normalized.split(' ') : [];
}

function hasAll(haystack: string, tokens: readonly string[]): boolean {
  return tokens.every((t) => haystack.includes(t));
}

function countIn(haystack: string, tokens: readonly string[]): number {
  return tokens.filter((t) => haystack.includes(t)).length;
}

function topicText(topic: HelpTopic): string {
  return [topic.title, topic.body, ...(topic.steps ?? [])].join(' ');
}

function sectionHeader(section: HelpSection): string {
  return [section.title, section.summary, ...(section.keywords ?? [])].join(' ');
}

function matchSection(section: HelpSection, tokens: readonly string[]): HelpHit | null {
  const header = normalizeText(sectionHeader(section));
  const title = normalizeText([section.title, ...(section.keywords ?? [])].join(' '));
  const titleScore = countIn(title, tokens) * SECTION_TITLE_WEIGHT;

  if (hasAll(header, tokens)) {
    return { section, topics: section.topics, score: titleScore + section.topics.length };
  }

  let score = titleScore;
  const topics = section.topics.filter((topic) => {
    const own = normalizeText(topicText(topic));
    if (!hasAll(`${header} ${own}`, tokens)) {
      return false;
    }
    const topicTitle = normalizeText(topic.title);
    score += countIn(topicTitle, tokens) * TOPIC_TITLE_WEIGHT + countIn(own, tokens) * TOPIC_BODY_WEIGHT;
    return true;
  });
  return topics.length ? { section, topics, score } : null;
}

/**
 * Busca na documentação. Todas as palavras da consulta precisam aparecer (sem acento, sem caixa)
 * no tópico ou no cabeçalho da seção. Se o cabeçalho sozinho bate, a seção vem inteira; senão,
 * só com os tópicos que batem. Título pesa mais que corpo. Consulta vazia devolve tudo.
 */
export function searchHelp(sections: readonly HelpSection[], query: string): HelpHit[] {
  const tokens = queryTokens(query);
  if (!tokens.length) {
    return sections.map((section) => ({ section, topics: section.topics, score: 0 }));
  }
  return sections
    .map((section, index) => ({ hit: matchSection(section, tokens), index }))
    .filter((r): r is { hit: HelpHit; index: number } => r.hit !== null)
    .sort((a, b) => b.hit.score - a.hit.score || a.index - b.index)
    .map((r) => r.hit);
}

/** Total de tópicos nos resultados. */
export function countTopics(hits: readonly HelpHit[]): number {
  return hits.reduce((sum, h) => sum + h.topics.length, 0);
}

/**
 * Quebra `text` em trechos marcando onde as palavras da consulta aparecem. Compara sem acento,
 * mas devolve o texto original ("Matrícula" continua com acento).
 */
export function highlightParts(text: string, query: string): HighlightPart[] {
  const tokens = queryTokens(query);
  if (!tokens.length || !text) {
    return [{ text, match: false }];
  }

  const chars = Array.from(text);
  let folded = '';
  const origin: number[] = [];
  chars.forEach((ch, i) => {
    for (const f of foldChar(ch)) {
      folded += f;
      origin.push(i);
    }
  });

  const marked = new Array<boolean>(chars.length).fill(false);
  for (const token of tokens) {
    let from = folded.indexOf(token);
    while (from !== -1) {
      for (let k = from; k < from + token.length; k++) {
        marked[origin[k]] = true;
      }
      from = folded.indexOf(token, from + token.length);
    }
  }

  const parts: HighlightPart[] = [];
  chars.forEach((ch, i) => {
    const last = parts[parts.length - 1];
    if (last && last.match === marked[i]) {
      parts[parts.length - 1] = { text: last.text + ch, match: last.match };
    } else {
      parts.push({ text: ch, match: marked[i] });
    }
  });
  return parts;
}
