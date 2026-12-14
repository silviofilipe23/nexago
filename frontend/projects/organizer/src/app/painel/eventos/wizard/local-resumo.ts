import type { TournamentCreateDraft } from '../../data/tournament-create.model';

/** Coluna fixa do passo "Local e datas": o que o organizador já definiu, em texto pronto. */
export interface LocationSummary {
  arena: string;
  place: string;
  courts: string;
  period: string;
  firstMatch: string;
  hasFirstMatch: boolean;
  capacity: string;
}

const DAY_MONTH = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit' });
const FULL_DATE = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric' });
const TIME = new Intl.DateTimeFormat('pt-BR', { hour: '2-digit', minute: '2-digit' });

function sameDay(a: Date, b: Date): boolean {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

/** "23/01 → 24/01/2027"; o ano repete só na virada de ano. Sem início, "A definir". */
export function periodLabel(startAt: Date | null, endAt: Date | null): string {
  if (!startAt) return 'A definir';
  if (!endAt || sameDay(startAt, endAt)) return FULL_DATE.format(startAt);
  const start = startAt.getFullYear() === endAt.getFullYear() ? DAY_MONTH.format(startAt) : FULL_DATE.format(startAt);
  return `${start} → ${FULL_DATE.format(endAt)}`;
}

/** "Aparecida de Goiânia, GO"; vazio quando nem cidade nem UF foram escolhidas. */
export function placeLabel(city: string, state: string): string {
  return [city.trim(), state.trim()].filter(Boolean).join(', ');
}

function courtsWord(n: number): string {
  return n === 1 ? 'quadra' : 'quadras';
}

export function locationSummary(d: TournamentCreateDraft): LocationSummary {
  const n = d.courtsCount;
  return {
    arena: d.locationName.trim() || 'Arena / clube',
    place: placeLabel(d.city, d.state) || 'Cidade a definir',
    courts: `${n} ${n === 1 ? 'quadra disponível' : 'quadras disponíveis'}`,
    period: periodLabel(d.startAt, d.endAt),
    firstMatch: d.firstMatchAt ? `${FULL_DATE.format(d.firstMatchAt)}, ${TIME.format(d.firstMatchAt)}` : 'Sem horário definido',
    hasFirstMatch: d.firstMatchAt !== null,
    capacity:
      n === 1
        ? 'Com 1 quadra, você pode rodar 1 partida por vez.'
        : `Com ${n} ${courtsWord(n)}, você pode rodar até ${n} partidas simultâneas por rodada.`,
  };
}
