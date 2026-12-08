/**
 * Helpers de projeto/paths do Firestore compartilhados — única fonte para os
 * caminhos legados sob `artifacts/{projectId}/public/data`.
 */

export function getFirebaseProjectId(): string {
  return process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT ||
    "volley-track-2dd3b";
}

export function artifactsPublicDataBase(projectId: string = getFirebaseProjectId()): string {
  return `artifacts/${projectId}/public/data`;
}

export function artifactsTeamsPath(projectId: string = getFirebaseProjectId()): string {
  return `${artifactsPublicDataBase(projectId)}/teams`;
}

export function artifactsMatchesPath(projectId: string = getFirebaseProjectId()): string {
  return `${artifactsPublicDataBase(projectId)}/matches`;
}

export function artifactsInscriptionsPath(projectId: string = getFirebaseProjectId()): string {
  return `${artifactsPublicDataBase(projectId)}/inscriptions`;
}

export function artifactsTournamentsPath(projectId: string = getFirebaseProjectId()): string {
  return `${artifactsPublicDataBase(projectId)}/tournaments`;
}

/** Sessões do Sorteio ao Vivo. Leitura pública (o telão abre sem login); escrita só via CF. */
export function artifactsDrawSessionsPath(projectId: string = getFirebaseProjectId()): string {
  return `${artifactsPublicDataBase(projectId)}/drawSessions`;
}

/**
 * Sorteio de brindes (`prizeDraws/{tournamentId}`). Leitura pública (telão e
 * comprovante abrem sem login); `entries/{uid}` só o próprio atleta e quem
 * gerencia o torneio. Escrita só via CF.
 */
export function artifactsPrizeDrawsPath(projectId: string = getFirebaseProjectId()): string {
  return `${artifactsPublicDataBase(projectId)}/prizeDraws`;
}

/**
 * Sorteio nexaGO para atletas (`raffles/{raffleId}`). Leitura pública fora de
 * rascunho (o link abre sem login); `entries/{uid}` só o próprio atleta e admin.
 * Escrita só via CF.
 */
export function artifactsRafflesPath(projectId: string = getFirebaseProjectId()): string {
  return `${artifactsPublicDataBase(projectId)}/raffles`;
}
