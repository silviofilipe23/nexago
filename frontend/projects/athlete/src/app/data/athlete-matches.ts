import type { Firestore } from 'firebase/firestore';
import {
  fetchAthleteTeams,
  fetchKobMatchesForSoloTeam,
  fetchMatchesForTeam,
  type ArenaMatch,
  type ArenaTeam,
  type AthleteTeams,
} from './teams-repository';

/**
 * Todas as partidas de torneio de um atleta: as das duplas e equipes dele mais as do Rei/Rainha da
 * Praia, onde ele se inscreve sozinho. É o ponto ÚNICO que o histórico, o perfil público e a home
 * consultam. De que lado ele jogou e se venceu, quem responde é `sideOf`/`outcomeOf`
 * (`tournaments/tournament-live.selectors.ts`), com `myTeamIds`.
 */
export interface AthleteMatches {
  /** As equipes listáveis. Inscrição individual fica de fora: não é equipe para nenhuma tela. */
  teams: ArenaTeam[];
  /** Ids com que o atleta aparece nas partidas: equipes e inscrições individuais. */
  myTeamIds: ReadonlySet<string>;
  /** Sem repetição, em qualquer estado. */
  matches: ArenaMatch[];
}

export interface AthleteMatchReaders {
  ofTeam(teamId: string): Promise<ArenaMatch[]>;
  ofSoloTeam(teamId: string): Promise<ArenaMatch[]>;
}

function newestFirst(a: ArenaTeam, b: ArenaTeam): number {
  return (b.createdAt?.getTime() ?? 0) - (a.createdAt?.getTime() ?? 0);
}

/** `maxTeams` limita cada grupo por conta própria: inscrição individual nunca tira a vez de uma
 *  dupla. Entre as individuais, uma por torneio, valem as mais novas. */
export async function collectAthleteMatches(teams: AthleteTeams, readers: AthleteMatchReaders, maxTeams?: number): Promise<AthleteMatches> {
  const listed = teams.listed.slice(0, maxTeams);
  const listedIds = new Set(listed.map((team) => team.id));
  const solo = teams.solo
    .filter((team) => !listedIds.has(team.id))
    .sort(newestFirst)
    .slice(0, maxTeams);
  const lists = await Promise.all([...listed.map((team) => readers.ofTeam(team.id)), ...solo.map((team) => readers.ofSoloTeam(team.id))]);
  return {
    teams: listed,
    myTeamIds: new Set([...listed, ...solo].map((team) => team.id)),
    matches: [...new Map(lists.flat().map((match) => [match.id, match])).values()],
  };
}

export async function fetchAthleteMatches(db: Firestore, projectId: string, uid: string, maxTeams?: number): Promise<AthleteMatches> {
  const teams = await fetchAthleteTeams(db, projectId, uid);
  const readers: AthleteMatchReaders = {
    ofTeam: (teamId) => fetchMatchesForTeam(db, projectId, teamId),
    ofSoloTeam: (teamId) => fetchKobMatchesForSoloTeam(db, projectId, teamId),
  };
  return collectAthleteMatches(teams, readers, maxTeams);
}
