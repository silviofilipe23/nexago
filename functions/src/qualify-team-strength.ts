/**
 * Pontuação de nível das inscrições para o remanejamento principal ↔ qualify — a MESMA conta do
 * sorteio ao vivo (`teamStrength`, gêmea de `team-level-score.ts` do portal): níveis declarados
 * em `public_profiles` e rating em `athleteRatings`.
 */
import type {Firestore} from "firebase-admin/firestore";
import {teamStrength, type AthleteRatingLite, type TeamStrength} from "./draw-pots";
import {drawSportCodeOf} from "./draw-sessions";
import {athleteRatingsPath} from "./rating-engine";
import {fetchDocsByIds} from "./qualify-side-move-io";

function str(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

/** Pontuação por id de inscrição. `athleteUidsById` = atletas de cada inscrição. */
export async function loadRegistrationStrengths(
  db: Firestore,
  projectId: string,
  tournament: Record<string, unknown>,
  athleteUidsById: ReadonlyMap<string, readonly string[]>,
): Promise<Map<string, TeamStrength>> {
  const sportCode = drawSportCodeOf(tournament);
  const allUids = [...new Set([...athleteUidsById.values()].flat())];
  const [profiles, ratingDocs] = await Promise.all([
    fetchDocsByIds(db, "public_profiles", allUids),
    fetchDocsByIds(db, athleteRatingsPath(projectId), sportCode ? allUids.map((u) => `${u}_${sportCode}`) : []),
  ]);

  const ratingOf = (uid: string): AthleteRatingLite | null => {
    const data = ratingDocs.get(`${uid}_${sportCode}`);
    const rating = data?.rating;
    if (typeof rating !== "number" || !Number.isFinite(rating)) return null;
    const rated = data?.ratedMatches;
    return {rating, ratedMatches: typeof rated === "number" ? rated : 0};
  };

  const out = new Map<string, TeamStrength>();
  for (const [id, uids] of athleteUidsById) {
    const levels = uids.map((uid) => {
      const p = profiles.get(uid) ?? {};
      const onboarding = (p.sportOnboarding ?? {}) as Record<string, unknown>;
      return {
        levelsBySport: (onboarding.levelsBySport ?? {}) as Record<string, string>,
        legacyLevel: str(p.level) || str(p.nivel) || null,
      };
    });
    out.set(id, teamStrength(levels, sportCode, uids.map(ratingOf)));
  }
  return out;
}
