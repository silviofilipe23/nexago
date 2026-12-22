export type TournamentGenderCat = 'M' | 'F' | 'Mix';
export type TournamentFormat = 'Dupla' | 'Individual';
export type TournamentListingStatus = 'open' | 'almost_full' | 'live' | 'ended';

/** Liga com uma ou mais etapas; cada etapa referencia torneios por `id`. */
export interface DiscoveryLeague {
  id: string;
  name: string;
  /** Ex.: "Temporada 2026" */
  seasonLabel?: string;
  city?: string;
  /** Capa cadastrada (`coverUrl`/`imageUrl` no Firestore); null = fallback de gradiente. */
  coverUrl: string | null;
  stages: DiscoveryLeagueStage[];
  /** Só na liga em escada (Ranking Escada, em que cada rodada é uma etapa). */
  ladder?: DiscoveryLadderInfo;
}

export interface DiscoveryLadderInfo {
  ladderId: string;
  acceptsNewcomers: boolean;
  ended: boolean;
  categories: TournamentGenderCat[];
  endsAt: Date | null;
}

export interface DiscoveryLeagueStage {
  id: string;
  /** Ex.: "Etapa Nordeste" */
  name: string;
  order: number;
  dateLabel?: string;
  /** Referências a `DiscoveryTournament.id` */
  tournamentIds: string[];
  /** Só na liga em escada: a situação da rodada, gravada pelo servidor. */
  state?: 'done' | 'current' | 'upcoming';
}

export interface DiscoveryTournament {
  id: string;
  name: string;
  location: string;
  city: string;
  dateLabel: string;
  startDate: Date;
  categories: TournamentGenderCat[];
  format: TournamentFormat;
  priceLabel: string;
  priceValue: number;
  spotsLeft: number;
  spotsTotal: number;
  status: TournamentListingStatus;
  featured: boolean;
  /** Vagas preenchidas — inscrições contadas em `inscriptions`, não o `enrolledCount` do doc do
   *  torneio (que nasce `0` e nunca é incrementado). Ver `tournament-discovery.spots.ts`. */
  enrolledCount: number;
  liveMatchesNow: number;
  /** O atleta logado já está inscrito neste torneio. */
  enrolled: boolean;
  /** Quando as inscrições ainda não abriram (null = já abertas ou torneio encerrado). */
  registrationOpensAt: Date | null;
  /** Capa cadastrada (`coverUrl`/`imageUrl` no Firestore); null = fallback de gradiente. */
  coverUrl: string | null;
  /** Quando faz parte de uma liga (redundante com MOCK_DISCOVERY_LEAGUES; útil para APIs). */
  leagueId?: string;
  leagueStageId?: string;
}

export type FilterCategory = 'all' | TournamentGenderCat;
export type FilterFormat = 'all' | TournamentFormat;
