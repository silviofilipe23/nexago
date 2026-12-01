import {type Firestore} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {deliverNotificationToUser} from "./notification-delivery";

export function buildBracketPublishedNotificationUrl(
  tournamentId: string,
  categoryId: string,
  format: string,
): string {
  const encodedCategory = encodeURIComponent(categoryId);
  if (format === "double_elimination") {
    return `/torneios/${tournamentId}/chave/${encodedCategory}`;
  }
  return `/torneios/${tournamentId}/chave?categoryId=${encodedCategory}`;
}

export function collectBracketAthleteUidsFromTeams(
  teams: Array<Record<string, unknown>>,
): string[] {
  const uids = new Set<string>();
  for (const team of teams) {
    for (const key of ["player1Id", "player2Id"] as const) {
      const id = team[key];
      if (typeof id === "string" && id.trim()) uids.add(id.trim());
    }
  }
  return [...uids];
}

export async function notifyBracketPublishedAthletes(params: {
  db: Firestore;
  projectId: string;
  tournamentId: string;
  categoryId: string;
  categoryLabel: string;
  format: string;
  teamIds: string[];
  teamsPath: (teamId: string) => string;
  /** Troca o aviso padrão de "chave publicada" (ex.: classificação pelo qualify). */
  message?: {title: string; body: string; type: string};
}): Promise<number> {
  const {
    db,
    tournamentId,
    categoryId,
    categoryLabel,
    format,
    teamIds,
    teamsPath,
  } = params;

  const teamRefs = teamIds
    .map((teamId) => teamId.trim())
    .filter((teamId) => teamId.length > 0)
    .map((teamId) => db.doc(teamsPath(teamId)));

  const teamDocs: Array<Record<string, unknown>> = [];
  if (teamRefs.length > 0) {
    const teamSnaps = await db.getAll(...teamRefs);
    for (const teamSnap of teamSnaps) {
      if (teamSnap.exists) teamDocs.push(teamSnap.data() ?? {});
    }
  }

  const athleteUids = collectBracketAthleteUidsFromTeams(teamDocs);
  if (athleteUids.length === 0) return 0;

  const url = buildBracketPublishedNotificationUrl(
    tournamentId,
    categoryId,
    format,
  );
  const title = params.message?.title ?? "Chave publicada";
  const body = params.message?.body ??
    `A chave de ${categoryLabel} foi publicada. Confira como ficou.`;
  const type = params.message?.type ?? "tournament_bracket_published";

  await Promise.all(
    athleteUids.map((userId) =>
      deliverNotificationToUser({
        userId,
        title,
        body,
        type,
        data: {tournamentId, categoryId, url},
      }).catch((error) => {
        logger.warn("notifyBracketPublishedAthletes: falha ao notificar", {
          userId,
          tournamentId,
          categoryId,
          error,
        });
      }),
    ),
  );

  return athleteUids.length;
}
