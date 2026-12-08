/**
 * Roteiro da bola pela arena do Open (`/open-2027`): cada parada é um lugar do torneio, com o
 * texto que a página mostra e a posição da bola, da câmera e das legendas técnicas na cena 3D.
 *
 * Da parada dos atletas em diante a página mostra o filme da arena (`public/video/open-2027/`,
 * gerado no Higgsfield em 08/12/2026) e `film` diz em que segundo dele cada parada aparece.
 *
 * Só dados e funções puras: a cena (`scene/open-scene.ts`, carregada sob demanda) e o palco
 * (`open-stage.ts`) leem daqui. Os textos repetem o que já está em `open-data.ts`; a mesa de
 * frutas e a máquina de açaí vieram do dono em 08/12/2026. Medidas da quadra são as oficiais do
 * vôlei de praia (16 m × 8 m, rede a 2,43 m no masculino e 2,24 m no feminino, antena de 1,80 m).
 */
import { EVENT_VENUE, GAME_COURTS, MAIN_DRAW_TEAMS, OPEN_CASH_PRIZES } from './open-data';

export type Vec3 = readonly [number, number, number];

/** Legenda técnica presa a um ponto da cena por uma linha fina. */
export interface StopNote {
  readonly label: string;
  readonly detail: string;
  readonly at: Vec3;
  /** Para que lado a linha sai do ponto (perto da borda da tela, o palco inverte). */
  readonly side: 'left' | 'right';
}

export interface JourneyStop {
  readonly id: string;
  /** Rótulo mono em caixa alta, acima do título. */
  readonly tag: string;
  readonly title: string;
  readonly text: string;
  readonly ball: Vec3;
  readonly camera: Vec3;
  readonly look: Vec3;
  /** 0 a 1: quanto as camadas da quadra se separam. */
  readonly explode: number;
  /** 0 a 1: quanto as silhuetas dos atletas aparecem. */
  readonly athletes: number;
  readonly notes: readonly StopNote[];
  /** Segundo do filme da arena em que a parada aparece. Sem ele, a parada é só da cena 3D. */
  readonly film?: number;
  /** Onde está o assunto no quadro do filme, de 0 (esquerda) a 1 (direita): a tela em pé corta em volta dele. */
  readonly filmFocus?: number;
}

/** Onde fica cada lugar da arena na cena (metros; a quadra central é a origem, rede no eixo Z). */
export const PLACES = {
  referee: [0, 0, -6.1],
  bench: [-5.5, 0, -7.6],
  fruit: [-12.5, 0, -7],
  acai: [-16, 0, -1.5],
  prizes: [-15.5, 0, 5],
  stage: [-8, 0, 12],
  gifts: [1.5, 0, 9.2],
} as const satisfies Record<string, Vec3>;

export const JOURNEY: readonly JourneyStop[] = [
  {
    id: 'saque',
    tag: '',
    title: '',
    text: '',
    ball: [5, 7, 8],
    camera: [5, 6.95, 8.31],
    look: [5, 7, 8],
    explode: 0,
    athletes: 0,
    notes: [],
  },
  {
    id: 'quadra',
    tag: '01 · A quadra',
    title: `${GAME_COURTS} quadras de jogo, uma de aquecimento.`,
    text: `${MAIN_DRAW_TEAMS * 4} duplas na areia do ${EVENT_VENUE}, em dupla eliminatória: toda dupla joga pelo menos duas vezes.`,
    ball: [-2.6, 3.3, 0.8],
    camera: [13.5, 6.8, 13],
    look: [0, 1, 0],
    explode: 0,
    athletes: 0,
    notes: [
      { label: 'Quadra', detail: '16 m × 8 m · areia', at: [-8, 0, 4], side: 'left' },
      { label: 'Rede', detail: '2,43 m masc. · 2,24 m fem.', at: [0, 2.43, -1.5], side: 'right' },
    ],
  },
  {
    id: 'anatomia',
    tag: '02 · Anatomia',
    title: 'Cada peça no seu lugar.',
    text: 'Areia, linhas, rede, antenas e a bola oficial do torneio, camada por camada.',
    ball: [0, 9.4, 0],
    camera: [18, 10.5, 17],
    look: [0, 4.2, 0],
    explode: 1,
    athletes: 0,
    notes: [
      { label: 'Bola', detail: 'Mikasa Beach Pro · oficial', at: [0, 9.4, 0], side: 'right' },
      { label: 'Antena', detail: '1,80 m · fibra de vidro', at: [0, 7.9, -4], side: 'right' },
      { label: 'Rede', detail: '8,5 m × 1 m', at: [0, 5.4, 3], side: 'left' },
      { label: 'Linhas', detail: 'fita de 5 cm', at: [8, 1.4, -4], side: 'right' },
      { label: 'Areia', detail: '16 m × 8 m', at: [-8, 0, 4], side: 'left' },
    ],
  },
  {
    id: 'atletas',
    tag: '03 · Os atletas',
    title: `Quatro categorias, ${MAIN_DRAW_TEAMS} duplas em cada.`,
    text: 'Iniciante e Open, no feminino e no masculino. Uniforme do torneio com o seu nome e o seu número.',
    ball: [-0.3, 2.86, 0.9],
    camera: [-6.8, 2.1, 6.6],
    look: [1.4, 1.55, 0],
    explode: 0,
    athletes: 1,
    film: 0.7,
    filmFocus: 0.55,
    notes: [
      { label: 'Bloqueio', detail: 'acima da fita', at: [0.42, 2.72, 0.9], side: 'right' },
      { label: 'Defesa', detail: 'manchete baixa', at: [4.4, 0.95, -1.1], side: 'right' },
    ],
  },
  {
    id: 'arbitro',
    tag: '04 · A arbitragem',
    title: 'Placar ponto a ponto.',
    text: 'Chave, horário do seu jogo, chamada para a quadra e placar no app. A quadra central passa ao vivo no YouTube da nexaGO, com narração.',
    ball: [1.1, 2.7, -5.4],
    camera: [4.6, 2.5, -12.2],
    look: [0.2, 1.75, -5.8],
    explode: 0,
    athletes: 1,
    film: 2.8,
    filmFocus: 0.62,
    notes: [
      { label: 'Cadeira do árbitro', detail: 'visão por cima da rede', at: [0, 2.05, -6.1], side: 'left' },
      { label: 'Placar', detail: 'ao vivo no app', at: [-1.05, 2.12, -6.6], side: 'left' },
    ],
  },
  {
    id: 'tempo',
    tag: '05 · Tempo pedido',
    title: 'Água gelada em toda quadra.',
    text: 'Nas cadeiras do tempo, o cooler fica aberto: água para os atletas em todas as quadras, com o gelo da Gelo Mineral.',
    ball: [-5.05, 1.05, -8.05],
    camera: [-3.4, 1.55, -11.6],
    look: [-5.4, 0.6, -7.6],
    explode: 0,
    athletes: 1,
    film: 4.6,
    filmFocus: 0.64,
    notes: [
      { label: 'Cooler', detail: 'Gelo Mineral · patrocinadora', at: [-5.0, 0.52, -8.1], side: 'right' },
      { label: 'Cadeiras', detail: 'uma dupla, um tempo', at: [-6.05, 1.03, -7.08], side: 'left' },
    ],
  },
  {
    id: 'frutas',
    tag: '06 · Mesa de frutas',
    title: 'Fruta fresca entre um jogo e outro.',
    text: 'Uma mesa de frutas montada para os atletas, do primeiro saque às finais.',
    ball: [-12.0, 1.45, -7.3],
    camera: [-11.2, 1.75, -10.9],
    look: [-12.5, 0.95, -7],
    explode: 0,
    athletes: 1,
    film: 7.0,
    filmFocus: 0.5,
    notes: [{ label: 'Mesa de frutas', detail: 'para os atletas', at: [-13.3, 1.0, -7], side: 'left' }],
  },
  {
    id: 'acai',
    tag: '07 · Açaí',
    title: 'Açaí na hora, direto da máquina.',
    text: 'A máquina da Fast Açaí fica na arena. E cada atleta ainda leva um tubo de açaí no kit.',
    ball: [-15.2, 1.55, -0.75],
    camera: [-11.8, 1.6, -2.9],
    look: [-16, 1.1, -1.5],
    explode: 0,
    athletes: 1,
    film: 8.8,
    filmFocus: 0.46,
    notes: [{ label: 'Máquina de açaí', detail: 'Fast Açaí · cota Prata', at: [-15.63, 1.62, -1.5], side: 'right' }],
  },
  {
    id: 'premios',
    tag: '08 · A premiação',
    title: 'Aqui não tem troféu. Tem anel.',
    text: `Anel de prata pura com cristais de zircônia para os campeões do Open, medalhas do 1º ao 3º lugar nas quatro categorias e, no Open, ${OPEN_CASH_PRIZES[1]}, ${OPEN_CASH_PRIZES[2]} e ${OPEN_CASH_PRIZES[3]}.`,
    ball: [-14.55, 1.42, 4.6],
    camera: [-13.25, 1.38, 6.5],
    look: [-14.42, 1.12, 5.65],
    explode: 0,
    athletes: 1,
    film: 11.2,
    filmFocus: 0.72,
    notes: [
      { label: 'Anel de campeão', detail: 'prata e zircônia · Open', at: [-14.3, 1.07, 5.9], side: 'right' },
      { label: 'Medalhas', detail: '1º ao 3º · 4 categorias', at: [-14.75, 1.3, 5.25], side: 'left' },
    ],
  },
  {
    id: 'show',
    tag: '09 · O show',
    title: 'Premiação e show ao vivo às 19h00.',
    text: 'Pódio com confetes e espumante, música ao vivo com o dueto Leduo e, nas finais, entrada das duplas debaixo de uma chuva de faíscas.',
    ball: [-8, 3.0, 9.2],
    camera: [-8.6, 2.0, 2.6],
    look: [-8, 1.9, 12],
    explode: 0,
    athletes: 1,
    film: 12.4,
    filmFocus: 0.5,
    notes: [
      { label: 'Palco', detail: 'Leduo · música ao vivo', at: [-8, 3.95, 12.6], side: 'right' },
      { label: 'Faíscas', detail: 'na entrada das finais', at: [-10.6, 1.3, 10.4], side: 'left' },
    ],
  },
  {
    id: 'brindes',
    tag: '10 · Kit e brindes',
    title: 'Ninguém sai de mãos vazias.',
    text: 'Uniforme, toalha personalizada, Carbogel, tubo de açaí e brindes dos patrocinadores. E ainda tem sorteio de um voucher de R$ 500 com a Larissa Dionizio PMU.',
    ball: [1.0, 1.42, 8.85],
    camera: [2.5, 1.65, 5.5],
    look: [1.5, 1.0, 9.2],
    explode: 0,
    athletes: 1,
    film: 14.6,
    filmFocus: 0.5,
    notes: [
      { label: 'Uniforme', detail: 'nome e número', at: [2.27, 1.84, 9.45], side: 'right' },
      { label: 'Brindes', detail: 'dos patrocinadores', at: [0.75, 0.98, 9.1], side: 'left' },
    ],
  },
];

/** Parte de cada trecho em que a cena fica parada na parada (o resto é viagem). */
const DWELL = 0.22;

export interface JourneyState {
  /** Parada de onde a bola sai e para onde vai. */
  readonly from: number;
  readonly to: number;
  /** 0 a 1 entre as duas, já suavizado. */
  readonly blend: number;
  /** Parada mais próxima: é dela a legenda na tela. */
  readonly active: number;
  /** 0 a 1: quanto a legenda da parada ativa aparece (some durante a viagem). */
  readonly focus: number;
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}

function easeInOut(t: number): number {
  return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
}

/**
 * Onde a bola está no roteiro para uma rolagem de 0 a 1. Cada trecho começa e termina parado
 * (DWELL), para a legenda ter tempo de ser lida, e a viagem do meio é suavizada.
 */
export function journeyState(progress: number, stops: number): JourneyState {
  const last = Math.max(0, stops - 1);
  const position = clamp01(progress) * last;
  const from = Math.min(Math.floor(position), Math.max(0, last - 1));
  const to = Math.min(from + 1, last);
  const local = position - from;
  const travel = clamp01((local - DWELL) / (1 - 2 * DWELL));
  const active = local < 0.5 ? from : to;
  const distance = local < 0.5 ? local : 1 - local;
  const focus = last === 0 ? 1 : clamp01(1 - (distance - DWELL * 0.6) / (DWELL * 0.9));
  return { from, to, blend: easeInOut(travel), active, focus };
}

/** Quanto do filme toca antes da primeira parada filmada, enquanto ele toma o lugar da cena 3D. */
const FILM_LEAD_SECONDS = 2;

export interface FilmFrame {
  /** Segundo do filme a mostrar. */
  readonly time: number;
  /** 0 a 1: quanto o filme cobre a cena 3D. */
  readonly cover: number;
  /** 0 a 1: ponto do quadro que fica no centro quando a tela corta os lados. */
  readonly focus: number;
}

/**
 * O que o filme da arena mostra num ponto do roteiro: entre duas paradas filmadas ele anda de um
 * tempo ao outro; chegando na primeira, entra por cima da cena 3D; fora delas, não aparece.
 */
export function filmFrame(state: JourneyState, stops: readonly JourneyStop[]): FilmFrame | null {
  const to = stops[state.to].film;
  const from = stops[state.from].film;
  if (to === undefined) return null;
  const toFocus = stops[state.to].filmFocus ?? 0.5;
  if (from === undefined) {
    const lead = Math.max(0, to - FILM_LEAD_SECONDS);
    return { time: lead + (to - lead) * state.blend, cover: clamp01((state.blend - 0.25) / 0.5), focus: toFocus };
  }
  const fromFocus = stops[state.from].filmFocus ?? 0.5;
  return { time: from + (to - from) * state.blend, cover: 1, focus: fromFocus + (toFocus - fromFocus) * state.blend };
}

/** Rolagem (0 a 1) em que a parada `index` fica parada no centro. */
export function progressOfStop(index: number, stops: number): number {
  const last = Math.max(1, stops - 1);
  return clamp01(index / last);
}
