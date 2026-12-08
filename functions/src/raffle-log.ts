import {createHash} from "node:crypto";
import type {RaffleLogEntry} from "./raffle-model";

/**
 * Registro encadeado do sorteio nexaGO — mesma ideia de `prize-draw-log.ts`.
 *
 * Receita (para quem verificar fora do servidor):
 *   genesis = sha256("nexago:sorteio:" + raffleId)
 *   hash    = sha256(join("\u0000", [prevHash, index, kind, uid, prizeId, detail, at.toMillis()]))
 * com `null` escrito como "\u0001" e números em decimal. `index` é 1-based.
 */

const SEP = "\u0000";
const NULL_MARK = "\u0001";

export const sha256 = (value: string): string => createHash("sha256").update(value, "utf8").digest("hex");

const field = (value: string | number | null): string => (value === null ? NULL_MARK : String(value));

export type RaffleLogDraft = Omit<RaffleLogEntry, "index" | "hash">;

export function raffleGenesisHash(raffleId: string): string {
  return sha256(`nexago:sorteio:${raffleId}`);
}

export function raffleLogHash(input: RaffleLogDraft & {index: number; prevHash: string}): string {
  return sha256(
    [
      input.prevHash,
      field(input.index),
      input.kind,
      field(input.uid),
      field(input.prizeId),
      field(input.detail),
      field(input.at.toMillis()),
    ].join(SEP),
  );
}

/** Acrescenta as entradas na ordem dada. Não muta `chain`. */
export function appendRaffleLog(
  chain: readonly RaffleLogEntry[],
  genesis: string,
  drafts: readonly RaffleLogDraft[],
): RaffleLogEntry[] {
  const out = [...chain];
  for (const draft of drafts) {
    const previous = out[out.length - 1];
    const index = out.length + 1;
    const prevHash = previous ? previous.hash : genesis;
    out.push({...draft, index, hash: raffleLogHash({...draft, index, prevHash})});
  }
  return out;
}

export type RaffleChainVerdict = {ok: true} | {ok: false; brokenAt: number};

export function verifyRaffleLogChain(genesis: string, entries: readonly RaffleLogEntry[]): RaffleChainVerdict {
  let prevHash = genesis;
  for (let i = 0; i < entries.length; i++) {
    const entry = entries[i]!;
    const position = i + 1;
    if (entry.index !== position || raffleLogHash({...entry, prevHash}) !== entry.hash) {
      return {ok: false, brokenAt: position};
    }
    prevHash = entry.hash;
  }
  return {ok: true};
}

/** Digest da lista sorteada: linhas "uid:tickets" ordenadas por uid. */
export function entriesDigest(entries: readonly {uid: string; tickets: number}[]): string {
  const lines = entries
    .map((e) => `${e.uid}:${e.tickets}`)
    .sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
  return sha256(lines.join("\n"));
}
