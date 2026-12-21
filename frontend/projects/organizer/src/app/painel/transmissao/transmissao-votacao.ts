import { spTimeLabel } from '../data/schedule-format';
import type { VotingConfig, VotingPhase, VotingStandings } from '../data/tournament-voting';

/** Regras do bloco "Votação do destaque" da tela Transmissão (C1). Puras: a tela só desenha. */

/** Votação ligada no torneio: chave geral E ao menos uma categoria. Doc ausente = desligada. */
export function votingOnFor(config: VotingConfig | null): boolean {
  return config?.enabled === true && Object.values(config.categories).some((c) => c.enabled);
}

export interface DestaqueRow {
  categoryId: string;
  name: string;
  /** "Helena Prates · anunciado 19:05" ou a situação ("votação aberta"). */
  detail: string;
  /** O "Mostrar agora" só existe depois do anúncio, com vencedor. */
  canShow: boolean;
  /** Por que está travado (aviso no lugar do botão). */
  reason: 'Depois do anúncio' | 'Ninguém votou' | null;
}

const PHASE_TEXT: Record<VotingPhase, string> = {
  waiting: 'aguardando a chave',
  open: 'votação aberta',
  final_stretch: 'reta final',
  closed: 'encerrada · falta anunciar',
  announced: 'anunciada',
  cancelled: 'cancelada',
};

const NAMES = new Intl.ListFormat('pt-BR', { type: 'conjunction' });

function rowOf(categoryId: string, name: string, s: VotingStandings | undefined): DestaqueRow {
  if (s?.phase !== 'announced') {
    return { categoryId, name, detail: PHASE_TEXT[s?.phase ?? 'waiting'], canShow: false, reason: 'Depois do anúncio' };
  }
  if (s.winners.length === 0) {
    return { categoryId, name, detail: 'ninguém votou', canShow: false, reason: 'Ninguém votou' };
  }
  const when = s.announcedAtMs != null ? `anunciado ${spTimeLabel(new Date(s.announcedAtMs))}` : 'anunciado';
  return { categoryId, name, detail: `${NAMES.format(s.winners.map((w) => w.name))} · ${when}`, canShow: true, reason: null };
}

/** Uma linha por categoria com votação ligada, na ordem das categorias do torneio. */
export function destaqueRowsOf(
  categories: readonly { id: string; name: string }[],
  config: VotingConfig | null,
  standings: Readonly<Record<string, VotingStandings>>,
): DestaqueRow[] {
  if (!config) return [];
  return categories.filter((c) => config.categories[c.id]?.enabled === true).map((c) => rowOf(c.id, c.name, standings[c.id]));
}
