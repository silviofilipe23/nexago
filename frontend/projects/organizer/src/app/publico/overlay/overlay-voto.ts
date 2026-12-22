import { votingLink, type VotingConfig, type VotingStandings } from '../../painel/data/tournament-voting';

/** Votação do destaque no overlay: chamada (V1/V2) e destaque eleito (V3).
 *
 *  Puro de propósito, como o ciclo da doação: a página só agenda timers e assina docs; o que
 *  entra no ar e com quais textos mora aqui e tem teste. */

/** Ciclo da chamada: entra 150 s depois de abrir, fica 20 s e volta a cada 300 s. */
export const VOTO_CYCLE = { atrasoSeg: 150, visivelSeg: 20, intervaloSeg: 300 } as const;

/** Tempo do destaque eleito (V3) no ar. */
export const DESTAQUE_VISIVEL_MS = 12_000;

const DEFAULT_AWARD = 'Melhor jogador da competição';
const TOP_LEADERS = 3;

export type OverlayVotoMode = 'off' | 'open' | 'final_stretch';

export interface OverlayVotoInput {
  config: VotingConfig | null;
  /** `votingStandings/{cat}` da categoria da partida no ar. */
  standings: VotingStandings | null;
  /** Categoria da partida no ar; `null` = nenhuma partida. */
  categoryId: string | null;
  categoryName: string;
  tournamentId: string;
  athleteBaseUrl: string;
}

export interface OverlayVotoLeader {
  name: string;
  pct: number;
}

export interface OverlayVotoView {
  mode: OverlayVotoMode;
  categoryName: string;
  awardLabel: string;
  prizeText: string;
  link: string;
  /** Vazio na reta final: nenhuma tela pública mostra números. */
  leaders: OverlayVotoLeader[];
}

export interface OverlayDestaqueView {
  /** Um nome; dois ou mais = prêmio dividido, empilhados. */
  names: string[];
  awardLabel: string;
  categoryName: string;
  /** "dupla com Tiago Sena" — só no vencedor único. */
  teamLabel: string;
  prizeText: string;
  sharedPrize: boolean;
  /** % dos pontos do vencedor; `null` no prêmio dividido. */
  pct: number | null;
}

function categoryOn(config: VotingConfig | null, categoryId: string | null): categoryId is string {
  return config?.enabled === true && categoryId != null && config.categories[categoryId]?.enabled === true;
}

function sameCategory(s: VotingStandings, categoryId: string): boolean {
  return s.categoryId === '' || s.categoryId === categoryId;
}

/** O que a chamada mostra para a partida no ar. Qualquer coisa fora de `open`/`final_stretch`
 *  (sem doc, categoria sem votação, aguardando, encerrada, anunciada, cancelada) é `off`. */
export function overlayVotoView(input: OverlayVotoInput): OverlayVotoView {
  const { config, standings: s, categoryId } = input;
  const catConfig = categoryId != null ? config?.categories[categoryId] : undefined;
  const live = categoryOn(config, categoryId) && s != null && sameCategory(s, categoryId);
  const mode: OverlayVotoMode = live && (s.phase === 'open' || s.phase === 'final_stretch') ? s.phase : 'off';
  return {
    mode,
    categoryName: input.categoryName,
    awardLabel: s?.awardLabel || catConfig?.customAwardName || config?.awardName || DEFAULT_AWARD,
    prizeText: s?.prizeText || catConfig?.prizeText || '',
    link: categoryId != null && input.tournamentId ? votingLink(input.athleteBaseUrl, input.tournamentId, categoryId) : '',
    leaders:
      mode === 'open' && s != null
        ? s.leaders.slice(0, TOP_LEADERS).map((l) => ({ name: l.name, pct: Math.round(l.pct) }))
        : [],
  };
}

/** Destaque eleito (V3): só depois de `announced` e com vencedor — o nome nunca vaza antes. */
export function overlayDestaqueView(s: VotingStandings | null, categoryName: string): OverlayDestaqueView | null {
  if (s?.phase !== 'announced' || s.winners.length === 0) return null;
  const shared = s.sharedPrize || s.winners.length > 1;
  const first = s.winners[0]!;
  return {
    names: s.winners.map((w) => w.name),
    awardLabel: s.awardLabel || DEFAULT_AWARD,
    categoryName,
    teamLabel: shared ? '' : first.teamLabel,
    prizeText: s.prizeText,
    sharedPrize: shared,
    pct: shared ? null : Math.round(first.pct),
  };
}

/** Duração da saída animada da doação (`doacao-out` 0.5 s): a chamada só entra depois dela. */
export const DOACAO_SAIDA_MS = 500;

/** A chamada e a doação dividem o canto superior direito: a chamada cede (inclusive enquanto
 *  a doação ainda anima a saída — passe `doacaoShow || doacaoSaindo`). */
export function voteCornerShow(votoWants: boolean, doacaoShow: boolean): boolean {
  return votoWants && !doacaoShow;
}
