/**
 * Liga em escada: o espelho do ranking em `leagues/{ladderId}`.
 *
 * O ranking mora em `ladders/**` (regras, grupos e placares próprios). Para o
 * atleta achar a temporada onde acha qualquer liga (listagem, busca, início,
 * site), cada ranking tem um doc em `leagues` com o MESMO id, `format:
 * "ladder"` e uma etapa por rodada. O espelho é derivado só do doc do ranking,
 * por gatilho: nenhum caminho de escrita precisa lembrar de atualizá-lo.
 *
 * As etapas não têm `tournamentIds`: a rodada não é um torneio. Quem precisa
 * da situação lê `state` da própria etapa.
 */
import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {Timestamp, getFirestore, type Firestore} from "firebase-admin/firestore";
import {buildLeagueSearchFields} from "../search-keywords";
import {addDays, parseDateKey, roundStartDate, roundWindow} from "./ladder-calendar";
import {LADDERS, parseLadder, type Data, type LadderDoc} from "./ladder-model";

export const LEAGUES = "leagues";
export const LADDER_LEAGUE_FORMAT = "ladder";

export type LadderStageState = "done" | "current" | "upcoming";

const MONTHS_PT = ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"];

/** "01/02 – 21/02": primeiro e último dia de jogo da rodada. */
function stageDateLabel(startKey: string, lastKey: string): string {
  const day = (key: string) => `${key.slice(8, 10)}/${key.slice(5, 7)}`;
  return `${day(startKey)} – ${day(lastKey)}`;
}

/** "fev – dez 2027"; no mesmo mês, "fev 2027"; sem fim definido, "a partir de fev 2027". */
function seasonLabel(startKey: string, lastKey: string | null): string {
  const month = (key: string) => MONTHS_PT[Number(key.slice(5, 7)) - 1]!;
  const year = (key: string) => key.slice(0, 4);
  if (!lastKey) return `a partir de ${month(startKey)} ${year(startKey)}`;
  const end = `${month(lastKey)} ${year(lastKey)}`;
  if (startKey.slice(0, 7) === lastKey.slice(0, 7)) return end;
  const start = year(startKey) === year(lastKey) ? month(startKey) : `${month(startKey)} ${year(startKey)}`;
  return `${start} – ${end}`;
}

function genderOf(label: string): "male" | "female" | "mixed" | null {
  const v = label.toLowerCase();
  if (v.includes("mist") || v.includes("mix")) return "mixed";
  if (v.includes("fem")) return "female";
  if (v.includes("masc")) return "male";
  return null;
}

/**
 * Quantas rodadas a temporada mostra: as planejadas ou, sem fim definido, a
 * atual e a próxima. Encerrada, só as que aconteceram.
 */
function stagesCount(ladder: LadderDoc): number {
  if (ladder.status === "closed" || ladder.status === "cancelled") return ladder.currentRound;
  if (ladder.finalRound != null) return Math.max(ladder.finalRound, ladder.currentRound);
  return ladder.currentRound + 1;
}

function stageState(ladder: LadderDoc, round: number): LadderStageState {
  if (round < ladder.currentRound) return "done";
  if (round > ladder.currentRound) return "upcoming";
  return ladder.status === "running" ? "current" : "done";
}

/**
 * Rascunho só aparece para o atleta se o organizador ligou "mostrar aos
 * atletas" (`listed`); rodando, aparece a não ser que ele tenha escondido.
 */
export function ladderListingStatus(ladder: LadderDoc, listed: unknown): "draft" | "open" | "closed" | "cancelled" {
  if (ladder.status === "cancelled") return "cancelled";
  if (listed === false) return "draft";
  if (ladder.status === "closed") return "closed";
  if (ladder.status === "running") return "open";
  return listed === true ? "open" : "draft";
}

function optionalText(raw: unknown): string | null {
  return typeof raw === "string" && raw.trim() ? raw.trim() : null;
}

/** O doc inteiro de `leagues/{ladderId}`, ou `null` se o ranking não tem data válida. */
export function ladderLeagueDoc(ladderId: string, raw: Data): Data | null {
  const ladder = parseLadder(raw);
  if (!parseDateKey(ladder.firstRoundStartsOn)) return null;
  const total = stagesCount(ladder);
  const stages = Array.from({length: total}, (_, i) => {
    const round = i + 1;
    const start = roundStartDate(ladder.firstRoundStartsOn, round, ladder.roundDurationDays);
    const window = roundWindow(start, ladder.roundDurationDays, ladder.timezone);
    return {
      id: `round-${round}`,
      name: `Rodada ${round}`,
      order: round,
      status: "defined",
      state: stageState(ladder, round),
      isGrandFinal: false,
      startAt: Timestamp.fromMillis(window.startsAtMs),
      endAt: Timestamp.fromMillis(window.endsAtMs),
      dateLabel: stageDateLabel(start, addDays(start, ladder.roundDurationDays - 1)),
      tournamentIds: [],
    };
  });
  const hasEnd = ladder.finalRound != null || ladder.status === "closed";
  const last = stages[stages.length - 1];
  const lastKey = last && hasEnd ?
    addDays(ladder.firstRoundStartsOn, total * ladder.roundDurationDays - 1) : null;
  const listingStatus = ladderListingStatus(ladder, raw.listed);
  const base: Data = {
    format: LADDER_LEAGUE_FORMAT,
    ladderId,
    // `listingStatus` diz se o atleta vê; a situação do ranking em si vai aqui.
    ladderStatus: ladder.status,
    managerId: ladder.managerId,
    name: ladder.name,
    sport: ladder.sport,
    description: optionalText(raw.description),
    organizationName: optionalText(raw.organizationName),
    city: optionalText(raw.city),
    state: optionalText(raw.state),
    coverUrl: optionalText(raw.coverUrl),
    seasonLabel: seasonLabel(ladder.firstRoundStartsOn, lastKey),
    seasonStartAt: Timestamp.fromMillis(
      roundWindow(ladder.firstRoundStartsOn, ladder.roundDurationDays, ladder.timezone).startsAtMs),
    seasonEndAt: lastKey && last ? last.endAt : null,
    plannedStagesCount: total,
    completedStagesCount: stages.filter((s) => s.state === "done").length,
    acceptsNewcomers: ladder.acceptsNewcomers,
    grandFinalEnabled: false,
    countingStagesMode: "all_stages",
    categories: ladder.divisions.map((d) => ({
      id: d.id,
      name: d.label,
      categoryName: d.label,
      genderType: genderOf(d.label),
    })),
    stages,
    listingStatus,
    status: listingStatus,
    createdAt: raw.createdAt ?? null,
    updatedAt: raw.updatedAt ?? null,
  };
  return {...base, keywords: buildLeagueSearchFields(base).keywords};
}

/** Regrava (ou apaga) o espelho de um ranking. Idempotente. */
export async function syncLadderLeague(db: Firestore, ladderId: string): Promise<"written" | "deleted" | "skipped"> {
  const ref = db.doc(`${LEAGUES}/${ladderId}`);
  // Lê o estado atual em vez do evento: gatilhos podem chegar fora de ordem.
  const snap = await db.doc(`${LADDERS}/${ladderId}`).get();
  if (!snap.exists) {
    await ref.delete();
    return "deleted";
  }
  const league = ladderLeagueDoc(ladderId, snap.data() as Data);
  if (!league) return "skipped";
  await ref.set(league);
  return "written";
}

export const onLadderLeagueSync = onDocumentWritten(`${LADDERS}/{ladderId}`, async (event) => {
  await syncLadderLeague(getFirestore(), event.params.ladderId);
});
