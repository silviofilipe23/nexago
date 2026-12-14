import { tournamentCoverOrDefault } from '@nexago/tournament-covers';
import { sportFirestoreValue, type TournamentCreateDraft } from '../../data/tournament-create.model';
import { periodLabel, placeLabel } from './local-resumo';

/** Limite da descrição no painel (contador do passo "Identidade"). */
export const TOURNAMENT_DESCRIPTION_MAX = 400;

/** Card de busca simulado do passo "Identidade" — como os atletas veem o torneio. */
export interface IdentityPreview {
  /** Capa enviada, senão a arte do esporte; `null` vira gradiente. */
  coverUrl: string | null;
  sport: string;
  title: string;
  hasTitle: boolean;
  description: string;
  hasDescription: boolean;
  /** Cidade e período, quando o passo 2 já tem algo; senão aponta pra ele. */
  place: string;
}

export function identityPreview(d: TournamentCreateDraft, coverUrl: string | null, sport: string): IdentityPreview {
  const title = d.name.trim();
  const description = d.description.trim();
  const place = placeLabel(d.city, d.state);
  const period = d.startAt ? periodLabel(d.startAt, d.endAt) : '';
  return {
    coverUrl: tournamentCoverOrDefault(coverUrl, sportFirestoreValue(d)),
    sport,
    title: title || 'Nome do torneio',
    hasTitle: title.length > 0,
    description: description || 'Conte o formato, os diferenciais da arena e a premiação.',
    hasDescription: description.length > 0,
    place: [place, period].filter(Boolean).join(' · ') || 'Local e datas no passo 2',
  };
}
