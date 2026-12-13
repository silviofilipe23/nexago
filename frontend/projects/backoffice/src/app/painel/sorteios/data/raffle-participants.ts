import type { AthleteBaseRow } from '../../atletas/data/athletes.repository';
import type { RaffleEntry } from './raffle';

/**
 * Lista de atletas do sorteio `selected` (quem a equipe escolhe). A base vem de
 * `getBackofficeAthleteBase` (a mesma da tela Atletas); quem conta é o atleta ATIVO. Escolhido que
 * saiu da base ativa (ficou inativo, apagou a conta) continua na lista, marcado, para poder tirar.
 */

export interface PickerAthlete {
  uid: string;
  name: string;
  /** Apelido ou e-mail, para separar homônimos. */
  detail: string | null;
  photoUrl: string | null;
  sportCode: string | null;
  level: string | null;
  /** Escolhido que não está (mais) na base ativa. */
  outsideBase: boolean;
}

/** Minúsculas e sem acento, para a busca. */
export function fold(value: string): string {
  return value
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase();
}

function nameOf(row: Pick<AthleteBaseRow, 'fullName' | 'displayName' | 'nickname' | 'email'>): string {
  return row.fullName ?? row.displayName ?? row.nickname ?? row.email ?? 'Atleta';
}

function fromRow(row: AthleteBaseRow, outsideBase: boolean): PickerAthlete {
  return {
    uid: row.uid,
    name: nameOf(row),
    detail: row.nickname ?? row.email,
    photoUrl: row.photoUrl,
    sportCode: row.sportCode,
    level: row.level,
    outsideBase,
  };
}

export const isPickableAthlete = (row: Pick<AthleteBaseRow, 'isAthlete' | 'status'>): boolean =>
  row.isAthlete && row.status === 'active';

/**
 * Atletas da lista, em ordem alfabética: a base ativa + os escolhidos que estão fora dela (do
 * cadastro, se ainda existe, ou da entrada do sorteio).
 */
export function pickerAthletes(
  base: readonly AthleteBaseRow[],
  selected: readonly string[],
  entries: ReadonlyMap<string, Pick<RaffleEntry, 'displayName' | 'photoUrl'>>,
): PickerAthlete[] {
  const byUid = new Map(base.map((r) => [r.uid, r]));
  const out = base.filter(isPickableAthlete).map((r) => fromRow(r, false));
  const listed = new Set(out.map((a) => a.uid));
  for (const uid of selected) {
    if (listed.has(uid)) continue;
    listed.add(uid);
    const row = byUid.get(uid);
    const entry = entries.get(uid);
    out.push(
      row
        ? fromRow(row, true)
        : {
            uid,
            name: entry?.displayName ?? 'Atleta',
            detail: null,
            photoUrl: entry?.photoUrl ?? null,
            sportCode: null,
            level: null,
            outsideBase: true,
          },
    );
  }
  return out.sort((a, b) => a.name.localeCompare(b.name, 'pt-BR') || (a.uid < b.uid ? -1 : 1));
}

/** Busca por nome, apelido/e-mail ou uid; `onlySelected` mostra só os marcados. */
export function filterPicker(
  list: readonly PickerAthlete[],
  term: string,
  selected: ReadonlySet<string>,
  onlySelected: boolean,
): PickerAthlete[] {
  const q = fold(term.trim());
  return list.filter((a) => {
    if (onlySelected && !selected.has(a.uid)) return false;
    if (!q) return true;
    return fold([a.name, a.detail, a.uid].filter(Boolean).join(' ')).includes(q);
  });
}

/** Marca ou desmarca um atleta, sem repetir e mantendo a ordem dos demais. */
export function toggleParticipant(selected: readonly string[], uid: string, on: boolean): string[] {
  const without = selected.filter((u) => u !== uid);
  return on ? [...without, uid] : without;
}

/** Marca todos de `uids` (os visíveis na busca), sem repetir. */
export function selectAll(selected: readonly string[], uids: readonly string[]): string[] {
  const have = new Set(selected);
  return [...selected, ...uids.filter((u) => !have.has(u))];
}

/** Desmarca todos de `uids` (os visíveis na busca). */
export function unselectAll(selected: readonly string[], uids: readonly string[]): string[] {
  const drop = new Set(uids);
  return selected.filter((u) => !drop.has(u));
}
