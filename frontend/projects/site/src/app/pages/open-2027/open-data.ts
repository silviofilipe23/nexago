/**
 * Conteúdo da página de pré-lançamento do nexaGO Beach Volley Open 2027.
 *
 * Tudo aqui vem do plano do torneio (decisões do dono até 02/12/2026). O que o plano marca como
 * "a definir" fica de fora de propósito: prêmio em dinheiro dos Iniciantes, formato do qualify e
 * parceiro de mídia. Desde 02/12 são 3 quadras de jogo (mais 1 de aquecimento) e o anel é só dos
 * campeões dos dois Open. A grade com 3 quadras está a definir no plano: a página mostra a grade
 * prevista (a de 4 quadras, finais mantidas às 14h30) e avisa que os horários vão ser confirmados.
 */

/** Destino de todo CTA da página: a lista de torneios do app. No Android com o app instalado o
 *  endereço abre o app (App Link de `/torneios`); nos demais abre a mesma lista no portal do
 *  atleta. Quando o torneio for criado, trocar pelo link dele. */
export const APP_TOURNAMENTS_URL = 'https://atleta.nexago.com.br/torneios';

export const EVENT_NAME = 'nexaGO Beach Volley Open';
export const EVENT_YEAR = '2027';
export const EVENT_VENUE = 'Vegeton Beach Club';

/** Datas no fuso de Brasília, que é onde o evento acontece. */
export const SIGNUP_OPENS_AT = new Date('2027-01-11T00:00:00-03:00');
export const SECOND_BATCH_STARTS_AT = new Date('2027-02-08T00:00:00-03:00');
export const SIGNUP_CLOSES_AT = new Date('2027-03-01T00:00:00-03:00');
export const EVENT_STARTS_AT = new Date('2027-03-13T07:00:00-03:00');

export interface Countdown {
  readonly days: number;
  readonly hours: number;
  readonly minutes: number;
  readonly seconds: number;
}

const SECOND = 1000;
const MINUTE = 60 * SECOND;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;

/** Tempo que falta até `target`; depois dele, tudo zero (nunca negativo). */
export function countdownTo(target: Date, now: Date): Countdown {
  const left = Math.max(0, target.getTime() - now.getTime());
  return {
    days: Math.floor(left / DAY),
    hours: Math.floor((left % DAY) / HOUR),
    minutes: Math.floor((left % HOUR) / MINUTE),
    seconds: Math.floor((left % MINUTE) / SECOND),
  };
}

export type SignupPhase = 'before' | 'first-batch' | 'second-batch' | 'closed';

/** Em que momento das inscrições `now` cai: muda a chamada da página sem novo deploy. */
export function signupPhase(now: Date): SignupPhase {
  const time = now.getTime();
  if (time < SIGNUP_OPENS_AT.getTime()) return 'before';
  if (time < SECOND_BATCH_STARTS_AT.getTime()) return 'first-batch';
  if (time < SIGNUP_CLOSES_AT.getTime()) return 'second-batch';
  return 'closed';
}

/** O que a contagem regressiva espera em cada fase. */
export function countdownTarget(phase: SignupPhase): { readonly label: string; readonly target: Date } {
  switch (phase) {
    case 'before':
      return { label: 'Inscrições abrem em', target: SIGNUP_OPENS_AT };
    case 'first-batch':
      return { label: '1º lote termina em', target: SECOND_BATCH_STARTS_AT };
    case 'second-batch':
      return { label: 'Inscrições fecham em', target: SIGNUP_CLOSES_AT };
    case 'closed':
      return { label: 'O primeiro saque é em', target: EVENT_STARTS_AT };
  }
}

/** Nome na regata: caixa alta, sem símbolos, no tamanho que cabe nas costas. */
export const JERSEY_NAME_MAX = 12;

export function jerseyName(raw: string): string {
  return raw
    .toLocaleUpperCase('pt-BR')
    .replace(/[^\p{L} .'-]/gu, '')
    .replace(/\s+/g, ' ')
    .trimStart()
    .slice(0, JERSEY_NAME_MAX);
}

/** Número da regata: de 0 a 99. */
export function jerseyNumber(raw: string): string {
  return raw.replace(/\D/g, '').slice(0, 2);
}

export const TICKER: readonly string[] = [
  '13 e 14 de março de 2027',
  '64 duplas',
  '128 jogos',
  '3 quadras de jogo',
  'Anel de campeão no Open',
  'Espumante no pódio',
  'Ao vivo no YouTube',
  'Prêmio em dinheiro no Open',
  'Uniforme com nome e número',
  'Sorteio de R$ 500',
  'Música ao vivo',
];

/** Frase do manifesto: cada palavra acende com a rolagem; as marcadas ficam em laranja. */
export const MANIFESTO: readonly { readonly word: string; readonly hot?: boolean }[] = [
  { word: 'Dois' },
  { word: 'dias.' },
  { word: 'Três' },
  { word: 'quadras.' },
  { word: 'Cento' },
  { word: 'e' },
  { word: 'vinte' },
  { word: 'e' },
  { word: 'oito' },
  { word: 'jogos.' },
  { word: 'Sessenta' },
  { word: 'e' },
  { word: 'quatro' },
  { word: 'duplas' },
  { word: 'na' },
  { word: 'areia.' },
  { word: 'E', hot: true },
  { word: 'um', hot: true },
  { word: 'anel', hot: true },
  { word: 'esperando', hot: true },
  { word: 'pelos', hot: true },
  { word: 'campeões', hot: true },
  { word: 'do', hot: true },
  { word: 'Open.', hot: true },
];

export interface Stat {
  readonly value: number;
  readonly label: string;
}

/** Quadras de jogo do torneio; a de aquecimento fica fora da conta. */
export const GAME_COURTS = 3;

export const STATS: readonly Stat[] = [
  { value: 64, label: 'duplas na chave principal' },
  { value: 128, label: 'jogos em dois dias' },
  { value: GAME_COURTS, label: 'quadras de jogo, mais 1 de aquecimento' },
  { value: 3, label: 'jogos garantidos para cada dupla' },
];

export type AttractionArt = 'ring' | 'sparks' | 'live' | 'prize' | 'podium' | 'app';

export interface Attraction {
  readonly art: AttractionArt;
  readonly tag: string;
  readonly title: string;
  readonly text: string;
}

export const ATTRACTIONS: readonly Attraction[] = [
  {
    art: 'ring',
    tag: 'Campeões',
    title: 'Anel de campeão',
    text: 'Aqui não tem troféu para dividir. Cada atleta campeão do Open Masculino e do Open Feminino leva para casa um anel personalizado.',
  },
  {
    art: 'sparks',
    tag: 'Finais',
    title: 'Entrada com chuva de faíscas',
    text: 'Nas quatro finais, as duplas entram na quadra central debaixo de uma chuva de faíscas. Do jeito que final merece.',
  },
  {
    art: 'live',
    tag: 'Transmissão',
    title: 'Ao vivo, com narrador',
    text: 'A quadra central passa no YouTube da nexaGO nos dois dias, com narração e placar na tela. Avise a família.',
  },
  {
    art: 'prize',
    tag: 'Open',
    title: 'Prêmio em dinheiro garantido',
    text: 'No Open Masculino e no Open Feminino o prêmio é garantido: R$ 1.000 para a dupla campeã, R$ 500 para a vice e R$ 300 para a terceira.',
  },
  {
    art: 'podium',
    tag: 'Pódio',
    title: 'Confetes, medalhas e espumante',
    text: 'Medalhas do primeiro ao terceiro lugar nas quatro categorias, pódio com confetes e espumante, e fotos para postar no mesmo dia.',
  },
  {
    art: 'app',
    tag: 'No app',
    title: 'Tudo no seu celular',
    text: 'Chave, horário do seu jogo, chamada para a quadra e placar ponto a ponto. E cada vitória pontua no ranking nexaGO.',
  },
];

export interface Category {
  readonly name: string;
  readonly gender: string;
  readonly level: string;
  readonly prize: string;
  readonly note: string;
  readonly open: boolean;
}

const INICIANTE_LEVEL = 'Para quem está no nível Iniciante 1 ou 2';
const OPEN_LEVEL = 'Do nível Intermediário para cima';
const INICIANTE_PRIZE = 'Medalhas do 1º ao 3º lugar';
const OPEN_PRIZE = 'R$ 1.000 · R$ 500 · R$ 300, anel e medalhas';
const INICIANTE_NOTE = 'Lotou? Abre lista de espera.';
const OPEN_NOTE = 'Passou de 16 duplas? Qualify na sexta, 12/03, vale 4 vagas.';

export const CATEGORIES: readonly Category[] = [
  { name: 'Iniciante', gender: 'Feminino', level: INICIANTE_LEVEL, prize: INICIANTE_PRIZE, note: INICIANTE_NOTE, open: false },
  { name: 'Iniciante', gender: 'Masculino', level: INICIANTE_LEVEL, prize: INICIANTE_PRIZE, note: INICIANTE_NOTE, open: false },
  { name: 'Open', gender: 'Feminino', level: OPEN_LEVEL, prize: OPEN_PRIZE, note: OPEN_NOTE, open: true },
  { name: 'Open', gender: 'Masculino', level: OPEN_LEVEL, prize: OPEN_PRIZE, note: OPEN_NOTE, open: true },
];

export const FORMAT_STEPS: readonly string[] = ['4 grupos de 4', 'Quartas', 'Semifinais', 'Final'];

export interface ScheduleMoment {
  readonly day: 'Sábado' | 'Domingo';
  readonly time: string;
  readonly title: string;
  readonly note: string;
  /** Finais na quadra central: ganham destaque e faíscas. */
  readonly final?: boolean;
}

/** Grade prevista (a de 4 quadras; com 3, os horários vão ser confirmados). A ordem é a do dia: a rolagem atravessa do sábado cedo ao pódio. */
export const SCHEDULE: readonly ScheduleMoment[] = [
  { day: 'Sábado', time: '07h00', title: 'Primeiro saque', note: 'Fase de grupos nas 3 quadras de jogo.' },
  { day: 'Domingo', time: '08h40', title: 'Quartas de final', note: 'Mata-mata em melhor de 3 sets.' },
  { day: 'Domingo', time: '12h40', title: 'Semifinais', note: 'Só quatro duplas por categoria seguem vivas.' },
  { day: 'Domingo', time: '14h30', title: 'Final Iniciante Feminino', note: 'Quadra central, ao vivo.', final: true },
  { day: 'Domingo', time: '15h30', title: 'Final Iniciante Masculino', note: 'Quadra central, ao vivo.', final: true },
  { day: 'Domingo', time: '16h30', title: 'Final Open Feminino', note: 'Quadra central, ao vivo.', final: true },
  { day: 'Domingo', time: '17h30', title: 'Final Open Masculino', note: 'Quadra central, ao vivo.', final: true },
  { day: 'Domingo', time: '18h40', title: 'Pódio', note: 'Anéis, medalhas, confetes e espumante.' },
];

export interface Batch {
  readonly name: string;
  readonly period: string;
  readonly perTeam: string;
  readonly perAthlete: string;
  readonly phase: SignupPhase;
}

export const BATCHES: readonly Batch[] = [
  { name: '1º lote', period: '11/01 a 07/02', perTeam: 'R$ 320', perAthlete: 'R$ 160 por atleta', phase: 'first-batch' },
  { name: '2º lote', period: '08/02 a 28/02', perTeam: 'R$ 360', perAthlete: 'R$ 180 por atleta', phase: 'second-batch' },
];

export const SIGNUP_FACTS: readonly string[] = [
  'Inscrição pelo app, com Pix ou cartão.',
  'Cada atleta pode pagar a sua metade.',
  'A vaga é da dupla assim que o pagamento cai.',
  'Idade mínima de 16 anos.',
];

export type SponsorSize = 'hero' | 'large' | 'medium' | 'small';

export interface SponsorTier {
  readonly name: string;
  /** Título da faixa na página. */
  readonly label: string;
  /** Quantos espaços a seção mostra para a cota. */
  readonly slots: number;
  readonly size: SponsorSize;
}

/**
 * Cotas de patrocínio do plano do torneio: 1 Master, 2 Ouro, 4 Prata e os apoiadores (sem limite
 * no plano; a seção reserva 4). Nenhuma marca foi anunciada, então cada espaço sai como reservado.
 * Quando uma cota fechar, a marca entra em `SPONSORS`.
 */
export const SPONSOR_TIERS: readonly SponsorTier[] = [
  { name: 'Master', label: 'Cota Master', slots: 1, size: 'hero' },
  { name: 'Ouro', label: 'Cota Ouro', slots: 2, size: 'large' },
  { name: 'Prata', label: 'Cota Prata', slots: 4, size: 'medium' },
  { name: 'Apoio', label: 'Apoiadores', slots: 4, size: 'small' },
];

export interface Sponsor {
  readonly tier: string;
  readonly name: string;
  /** Caminho do logo em `public/`. */
  readonly logo: string;
}

/** Marcas confirmadas. Vazio de propósito até a primeira cota fechar. */
export const SPONSORS: readonly Sponsor[] = [];

export interface SponsorSlot {
  readonly tier: string;
  /** Posição dentro da cota, a partir de 1. */
  readonly position: number;
  /** `null` = espaço ainda reservado. */
  readonly sponsor: Sponsor | null;
}

/** Os espaços de uma cota: primeiro as marcas confirmadas, depois os reservados que sobram. */
export function sponsorSlots(tier: SponsorTier, sponsors: readonly Sponsor[]): readonly SponsorSlot[] {
  const confirmed = sponsors.filter((sponsor) => sponsor.tier === tier.name);
  const total = Math.max(tier.slots, confirmed.length);
  return Array.from({ length: total }, (_, index) => ({
    tier: tier.name,
    position: index + 1,
    sponsor: confirmed[index] ?? null,
  }));
}

export type KitIcon = 'jersey' | 'wristband' | 'towel' | 'gel' | 'gift';

export interface KitItem {
  readonly icon: KitIcon;
  readonly name: string;
  readonly text: string;
}

/**
 * O kit do atleta, como o dono definiu em 01/12/2026: uniforme, pulseira, toalha personalizada,
 * Carbogel e brindes dos patrocinadores. A pulseira é a de credencial do plano do torneio ("só quem
 * tem pulseira entra na área das quadras"). Sem quantidade, tamanho, valor nem marca de patrocinador: nada disso
 * está definido, e os brindes ficam genéricos de propósito.
 */
export const KIT_ITEMS: readonly KitItem[] = [
  { icon: 'jersey', name: 'Uniforme', text: 'As duas peças do uniforme do torneio, com o seu nome e o seu número.' },
  { icon: 'wristband', name: 'Pulseira', text: 'A sua credencial: é ela que libera a entrada na área das quadras.' },
  { icon: 'towel', name: 'Toalha personalizada', text: 'Para levar para a areia nos dois dias de jogo.' },
  { icon: 'gel', name: 'Carbogel', text: 'Energia à mão entre um jogo e outro.' },
  { icon: 'gift', name: 'Brindes dos patrocinadores', text: 'Alguns brindes das marcas que apoiam o torneio.' },
];

/** Retirada do kit, como está no plano do torneio. */
export const KIT_PICKUP: readonly { readonly day: string; readonly time: string }[] = [
  { day: 'Sexta, 12/03', time: 'das 16h às 20h' },
  { day: 'Sábado, 13/03', time: 'a partir das 6h30' },
];

/** Quem oferece um brinde, um sorteio ou uma atração. O Instagram é o usuário, sem a arroba. */
export interface Partner {
  readonly name: string;
  readonly instagram?: string;
}

export function instagramUrl(handle: string): string {
  return `https://www.instagram.com/${handle}/`;
}

const MAXIMIZE: Partner = { name: 'Maximize Fisioterapia' };

export type PodiumPlace = 1 | 2 | 3;

export const PODIUM_PLACES: readonly { readonly place: PodiumPlace; readonly label: string }[] = [
  { place: 1, label: 'Campeões' },
  { place: 2, label: 'Vice-campeões' },
  { place: 3, label: '3º lugar' },
];

export interface PodiumGift {
  readonly place: PodiumPlace;
  /** O que vai em letras grandes no vale. */
  readonly value: string;
  /** Complemento do valor, logo abaixo dele. */
  readonly caption: string;
  readonly text: string;
  readonly partner: Partner;
}

/**
 * Brindes dos parceiros para quem sobe no pódio (decisão do dono em 02/12/2026). Para incluir
 * outro, basta mais uma linha com o lugar do pódio: a seção empilha os vales de cada degrau.
 * Em quais categorias vale e se é por atleta ou por dupla ainda não foi definido: a página não diz.
 */
export const PODIUM_GIFTS: readonly PodiumGift[] = [
  { place: 1, value: 'Grátis', caption: 'uma sessão', text: 'Uma sessão gratuita na Maximize Fisioterapia.', partner: MAXIMIZE },
  { place: 2, value: '50%', caption: 'de desconto', text: 'Voucher de 50% de desconto na sessão da Maximize Fisioterapia.', partner: MAXIMIZE },
  { place: 3, value: '30%', caption: 'de desconto', text: 'Voucher de 30% de desconto na sessão da Maximize Fisioterapia.', partner: MAXIMIZE },
];

export function podiumGiftsFor(place: PodiumPlace, gifts: readonly PodiumGift[]): readonly PodiumGift[] {
  return gifts.filter((gift) => gift.place === place);
}

export type ExtraKind = 'draw' | 'show' | 'gift';

/** Rótulo de cada tipo; o desenho do cartão também sai do tipo. */
export const EXTRA_KIND_LABEL: Readonly<Record<ExtraKind, string>> = {
  draw: 'Sorteio',
  show: 'Atração',
  gift: 'Brinde',
};

export interface Extra {
  readonly kind: ExtraKind;
  /** A chamada em letras grandes: o prêmio, o nome da atração, o brinde. */
  readonly headline: string;
  readonly text: string;
  readonly partner: Partner;
}

/**
 * Sorteios, atrações e brindes fora da quadra (decisão do dono em 02/12/2026). Um item novo é
 * mais uma linha aqui. Dia, horário e quem concorre ao sorteio ainda não foram definidos.
 */
export const EXTRAS: readonly Extra[] = [
  {
    kind: 'draw',
    headline: 'R$ 500',
    text: 'Sorteio de um voucher de R$ 500 em procedimentos com a Larissa Dionizio PMU.',
    partner: { name: 'Larissa Dionizio PMU', instagram: 'larissadioniziopmu' },
  },
  {
    kind: 'show',
    headline: 'Leduo',
    text: 'Música ao vivo com o dueto Leduo.',
    partner: { name: 'Leduo', instagram: 'leduooficial' },
  },
];
