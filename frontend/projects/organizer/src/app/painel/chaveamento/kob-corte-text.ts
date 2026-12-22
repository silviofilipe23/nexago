import { kobWords, type KobWordGender } from '../data/kob-words';
import type { KobStageView } from './kob-fases';
import { bestPlaceText, cutShape, joinNames, kobGroupName, nameIn, numberWord, pick, plural, signedText, type KobNames } from './kob-fases-format';
import { rowsOf } from './kob-fases-text';

/** O que o corte define: a fase a montar ou a final. */
export type KobCutTarget = number | 'final';

/** O empate na linha de corte como o diálogo de ordem mostra. Puro. */

export interface KobTieRow {
  id: string;
  name: string;
  position: string;
  fate: string;
  isIn: boolean;
}

export interface KobTieView {
  title: string;
  description: string;
  hint: string;
  rows: KobTieRow[];
  /** Quantos deste empate ficam dentro. */
  cutAfter: number;
}

function tieFate(input: { target: KobCutTarget; isIn: boolean; slot: number; place: number | null; source: KobStageView; gender: KobWordGender }): string {
  const { target, isIn, slot, place, source, gender } = input;
  if (!isIn) return target === 'final' && slot === 2 ? 'Fica em 3º lugar' : 'Fica fora';
  if (target === 'final') return `Vai à final, escolhe ${slot === 0 ? 'primeiro' : 'depois'}`;
  const { direct, extra } = cutShape(source);
  if (place === null) return `Passa como ${kobWords(gender).ordinal(slot + 1)} da lista`;
  return place > direct ? `Passa como ${bestPlaceText(place, extra, gender)}` : `Passa como ${kobWords(gender).ordinal(place)} do grupo`;
}

/** Um empate na ordem que o organizador montou até agora. */
export function kobTieView(input: {
  /** A fase que terminou empatada. */
  source: KobStageView;
  order: readonly string[];
  proposed: readonly string[];
  target: KobCutTarget;
  gender: KobWordGender;
  names: KobNames;
}): KobTieView {
  const { source, order, proposed, target, gender, names } = input;
  const words = kobWords(gender);
  const entries = rowsOf(source).filter(({ row }) => order.includes(row.teamId));
  const groups = [...new Set(entries.map(({ groupId }) => groupId))];
  const isOneGroup = groups.length === 1;
  const places = entries.map(({ row }) => row.place).sort((a, b) => a - b);
  const slots = proposed.flatMap((id, index) => (order.includes(id) ? [index] : []));
  const cutAfter = slots.length;
  const sample = entries[0]?.row;
  const everyone = joinNames(order.map((id) => nameIn(names, id)));
  const each = pick(gender, 'cada uma', 'cada um');
  const campaign = isOneGroup && sample ? `: ${sample.wins} ${plural(sample.wins, 'vitória', 'vitórias')} e saldo ${sample.balance === 0 ? 'zero' : signedText(sample.balance)} ${each}` : '';
  const stageTitle = isOneGroup ? `Confirme a ordem do ${kobGroupName(groups[0]!, source.tables.length)}` : 'Confirme a ordem de quem disputa a última vaga';
  return {
    title: target === 'final' ? 'Confirme quem vai à final' : stageTitle,
    description: `${everyone} empataram em todos os critérios${campaign}.`,
    hint: cutAfter === 1 ? `Passa ${pick(gender, 'a primeira', 'o primeiro')} da sua ordem.` : `Passam ${pick(gender, 'as', 'os')} ${numberWord(cutAfter, gender).toLowerCase()} ${pick(gender, 'primeiras', 'primeiros')} da sua ordem.`,
    rows: order.map((id, index) => {
      const place = isOneGroup ? (places[index] ?? null) : null;
      const isIn = index < cutAfter;
      const slot = isIn ? slots[index]! : proposed.length + index - cutAfter;
      return { id, name: nameIn(names, id), position: words.ordinal(place ?? index + 1), fate: tieFate({ target, isIn, slot, place, source, gender }), isIn };
    }),
    cutAfter,
  };
}

/** Por que esta ordem não pode ser confirmada. `position` é a da lista que a pessoa ocupa. */
export function kobImpossibleOrderText(name: string, position: number, gender: KobWordGender): string {
  return `${name} não pode ficar na posição ${position}. Cada posição só pode ser trocada entre atletas ${pick(gender, 'empatadas', 'empatados')} na mesma colocação.`;
}
