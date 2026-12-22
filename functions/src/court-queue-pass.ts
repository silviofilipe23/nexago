/**
 * Fila de uma quadra na cascata, deixando passar quem pode jogar.
 *
 * `allocateCourtSlots` aloca em ordem. Quando a partida da vez está ATRASADA e
 * ainda tem de esperar (a equipe joga em outra quadra na mesma hora), a quadra
 * ficava parada e a fila inteira esperava junto. Aqui essa partida sai da
 * frente: as seguintes jogam, e ela volta no ponto em que a espera total da
 * fila fica menor. Quem passa na frente pode atrasá-la um pouco, mas só quando
 * ganha mais tempo do que tira.
 *
 * A troca fica gravada nos horários publicados, e é deles que a fila parte no
 * recálculo seguinte: voltar ao `matchNumber` desfaria a troca na partida
 * seguinte.
 */

import {
  allocateCourtSlots,
  compareByMatchNumber,
  matchTeamIds,
  type CourtAllocationSlot,
} from "./match-schedule-allocation";

type AllocationParams = Parameters<typeof allocateCourtSlots>[0];
type MatchDoc = FirebaseFirestore.QueryDocumentSnapshot;

/**
 * Duelo de duas equipes já definidas: só ele sai da frente, e só ele passa.
 * Partida com lado em aberto pode depender justamente de quem ficou esperando,
 * e rodada com elenco (ou formato com agenda própria) segue a ordem dela.
 */
function isFixedTeamDuel(data: FirebaseFirestore.DocumentData): boolean {
  const sides = [data.teamAId, data.teamBId].map((side) => String(side ?? "").trim());
  const occupied = matchTeamIds(data);
  return sides[0] !== "" && sides[1] !== "" && sides[0] !== sides[1] &&
    occupied.length === 2 && occupied[0] === sides[0] && occupied[1] === sides[1];
}

function moved<T>(items: readonly T[], from: number, to: number): T[] {
  const rest = [...items.slice(0, from), ...items.slice(from + 1)];
  return [...rest.slice(0, to), items[from], ...rest.slice(to)];
}

/**
 * Ordem de partida da fila: o `matchNumber`, com cada sequência de duelos
 * definidos na ordem em que está PUBLICADA. Nenhum duelo cruza uma partida que
 * não é duelo definido, então ela continua depois de todas as de número menor.
 */
function publishedQueue(
  docs: readonly MatchDoc[],
  published: Readonly<Record<string, Date>>,
): MatchDoc[] {
  const byNumber = [...docs].sort((a, b) => compareByMatchNumber(a.data(), b.data()));
  // Cada partida que não é duelo definido fecha um trecho e abre o seguinte.
  const stretchOf = byNumber.map((_, index) =>
    byNumber.slice(0, index + 1).filter((doc) => !isFixedTeamDuel(doc.data())).length);
  const isTimedDuel = (doc: MatchDoc): boolean =>
    isFixedTeamDuel(doc.data()) && published[doc.id] !== undefined;
  // Os duelos com horário trocam de lugar só entre si, dentro do trecho. O
  // `sort` é estável: horário igual mantém a ordem do número.
  const timed = byNumber
    .map((doc, index) => ({doc, stretch: stretchOf[index]}))
    .filter(({doc}) => isTimedDuel(doc))
    .sort((a, b) =>
      a.stretch - b.stretch || published[a.doc.id].getTime() - published[b.doc.id].getTime());
  const timedBefore = (index: number): number =>
    byNumber.slice(0, index).filter(isTimedDuel).length;
  return byNumber.map((doc, index) => (isTimedDuel(doc) ? timed[timedBefore(index)].doc : doc));
}

/** Mesmos parâmetros de `allocateCourtSlots`. Não altera o estado recebido. */
export function allocateCourtQueue(params: AllocationParams): CourtAllocationSlot[] {
  const {unscheduled, courts, ...state} = params;
  const published = params.publishedStartById ?? {};

  // Todo o estado que a alocação muta entra copiado: cada tentativa de ordem
  // parte do mesmo ponto, e nenhuma deixa rastro na seguinte.
  const run = (order: readonly MatchDoc[]): CourtAllocationSlot[] =>
    allocateCourtSlots({...structuredClone(state), courts, unscheduled: [...order], keepOrder: true});
  const totalWait = (slots: readonly CourtAllocationSlot[]): number =>
    slots.reduce((sum, slot) => sum + slot.start.getTime(), 0);

  /** Atrasada, e a quadra parada antes dela: está presa, não só esperando a vez. */
  const isStuck = (slots: readonly CourtAllocationSlot[], index: number): boolean => {
    const slot = slots[index];
    const publishedStart = published[slot.matchId];
    if (!publishedStart || slot.start <= publishedStart) return false;
    const previous = slots.slice(0, index).reverse().find((other) => other.courtId === slot.courtId);
    if (previous) return slot.start > previous.end;
    const courtFree = params.courtBusyUntil[slot.courtId];
    return slot.start > (courtFree && courtFree > params.dayStart ? courtFree : params.dayStart);
  };

  let order = publishedQueue(unscheduled, published);
  let slots = run(order);
  let index = 0;
  while (index < order.length) {
    let best = {order, slots, total: totalWait(slots)};
    if (isFixedTeamDuel(order[index].data()) && isStuck(slots, index)) {
      // Tenta recolocá-la depois de 1, 2, 3... das seguintes, enquanto forem
      // duelos definidos. Empate fica com a menor mudança de ordem.
      for (let to = index + 1; to < order.length && isFixedTeamDuel(order[to].data()); to++) {
        const candidate = moved(order, index, to);
        const candidateSlots = run(candidate);
        const total = totalWait(candidateSlots);
        if (total < best.total) best = {order: candidate, slots: candidateSlots, total};
      }
    }
    if (best.order === order) {
      index++;
      continue;
    }
    // Quem assumiu esta posição é avaliado de novo. Cada troca diminui a
    // espera total, então isto termina.
    order = best.order;
    slots = best.slots;
  }
  return slots;
}
