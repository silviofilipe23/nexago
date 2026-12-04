import {createHash} from "node:crypto";
import type {PrizeLogEntry} from "./prize-draw-model";

/**
 * Registro encadeado do sorteio de brindes — mesma ideia de `draw-log.ts`.
 *
 * Cada entrada carrega, no hash, o hash da anterior: adulterar, reordenar ou
 * remover uma entrada quebra tudo que vem depois. O comprovante público refaz a
 * conta com `verifyPrizeLogChain`.
 *
 * Receita (para quem verificar fora do servidor):
 *   genesis = sha256("nexago:brindes:" + tournamentId)
 *   hash    = sha256(join("\u0000", [prevHash, index, kind, prizeId, awardIndex,
 *                                     uid, eligibleCount, at.toMillis()]))
 * com `null` escrito como "\u0001" (não colide com string vazia) e números em
 * decimal. `prevHash` da primeira entrada é o genesis; `index` é 1-based.
 */

const SEP = "\u0000";
const NULL_MARK = "\u0001";

const sha256 = (value: string): string => createHash("sha256").update(value, "utf8").digest("hex");

const field = (value: string | number | null): string => (value === null ? NULL_MARK : String(value));

/** O que a callable informa; `index`, `prevHash` e `hash` saem da cadeia. */
export type PrizeLogDraft = Omit<PrizeLogEntry, "index" | "hash">;

/** Campos que entram no hash. */
export interface PrizeLogHashInput extends PrizeLogDraft {
  index: number;
  prevHash: string;
}

export function prizeDrawGenesisHash(tournamentId: string): string {
  return sha256(`nexago:brindes:${tournamentId}`);
}

export function prizeLogHash(input: PrizeLogHashInput): string {
  return sha256(
    [
      input.prevHash,
      field(input.index),
      input.kind,
      field(input.prizeId),
      field(input.awardIndex),
      field(input.uid),
      field(input.eligibleCount),
      field(input.at.toMillis()),
    ].join(SEP),
  );
}

/** Próxima entrada da cadeia. Não muta `chain`. */
export function appendPrizeLog(
  chain: readonly PrizeLogEntry[],
  genesis: string,
  draft: PrizeLogDraft,
): PrizeLogEntry {
  const previous = chain[chain.length - 1];
  const index = chain.length + 1;
  const prevHash = previous ? previous.hash : genesis;
  return {
    index,
    at: draft.at,
    kind: draft.kind,
    prizeId: draft.prizeId,
    awardIndex: draft.awardIndex,
    uid: draft.uid,
    eligibleCount: draft.eligibleCount,
    hash: prizeLogHash({...draft, index, prevHash}),
  };
}

export type PrizeChainVerdict = {ok: true} | {ok: false; brokenAt: number};

/** `brokenAt` é a posição (1-based) na lista recebida da primeira entrada que não confere. */
export function verifyPrizeLogChain(genesis: string, entries: readonly PrizeLogEntry[]): PrizeChainVerdict {
  let prevHash = genesis;
  for (let i = 0; i < entries.length; i++) {
    const entry = entries[i]!;
    const position = i + 1;
    if (entry.index !== position || prizeLogHash({...entry, prevHash}) !== entry.hash) {
      return {ok: false, brokenAt: position};
    }
    prevHash = entry.hash;
  }
  return {ok: true};
}
