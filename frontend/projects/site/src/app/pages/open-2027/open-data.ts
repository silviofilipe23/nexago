/**
 * Conteúdo da página de pré-lançamento do nexaGO Beach Volley Open 2027.
 *
 * Tudo aqui vem do plano do torneio (decisões do dono até 02/12/2026). O que o plano marca como
 * "a definir" fica de fora de propósito: prêmio em dinheiro dos Iniciantes, formato do qualify e
 * parceiro de mídia. O anel é só dos campeões dos dois Open. Desde 03/12 o torneio é num dia só,
 * sábado 13/03, em 4 quadras de jogo (mais 1 de aquecimento), com as categorias em dupla
 * eliminatória: congresso técnico às 07h30, primeiro saque às 08h00, semifinais da chave dos
 * vencedores às 17h30, finais às 18h00, premiação com show ao vivo às 19h00 e resenha liberada às
 * 19h01 (dono, 03/12/2026).
 * A chave principal tem 16 duplas por categoria; no Open, passando disso, o qualify entra sozinho e
 * vale 4 vagas, e a preferência nas outras 12 é das duplas de nível Open (dono, 03/12/2026). O
 * formato do qualify continua de fora.
 * Também de 02/12: prêmio do Open em R$ 2.000, R$ 1.200 e R$ 800, inscrição isenta na próxima etapa
 * para os pódios do Iniciante e uniforme diferenciado para o top 3 do ranking de equipes.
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
export const EVENT_STARTS_AT = new Date('2027-03-13T08:00:00-03:00');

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
  '13 de março de 2027',
  '64 duplas',
  'Dupla eliminatória',
  '4 quadras de jogo',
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
  { word: 'Um' },
  { word: 'dia.' },
  { word: 'Quatro' },
  { word: 'quadras.' },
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
export const GAME_COURTS = 4;

export const STATS: readonly Stat[] = [
  { value: 64, label: 'duplas na chave principal' },
  { value: 4, label: 'categorias' },
  { value: GAME_COURTS, label: 'quadras de jogo, mais 1 de aquecimento' },
  { value: 2, label: 'jogos garantidos para cada dupla' },
];

/**
 * Prêmio em dinheiro do Open por lugar do pódio (valores do dono em 02/12/2026; antes eram
 * R$ 1.000, R$ 500 e R$ 300). Tudo que mostra o prêmio na página lê daqui.
 */
export const OPEN_CASH_PRIZES: Readonly<Record<1 | 2 | 3, string>> = {
  1: 'R$ 2.000',
  2: 'R$ 1.200',
  3: 'R$ 800',
};

export type AttractionArt = 'ring' | 'sparks' | 'live' | 'prize' | 'podium' | 'app';

export interface Attraction {
  readonly art: AttractionArt;
  readonly tag: string;
  readonly title: string;
  readonly text: string;
  /** Segundo parágrafo, opcional, no mesmo estilo do texto. */
  readonly detail?: string;
}

export const ATTRACTIONS: readonly Attraction[] = [
  {
    art: 'ring',
    tag: 'Campeões',
    title: 'Anel de campeão',
    text: 'Aqui não tem troféu para dividir. Cada atleta campeão do Open Masculino e do Open Feminino leva para casa um anel personalizado.',
    detail:
      'O anel será de prata pura com cristais de zircônia. Uma verdadeira joia que será a marca dos eventos da nexaGO. Só os melhores terão o prazer de usá-lo.',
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
    text: 'A quadra central passa no YouTube da nexaGO, com narração e placar na tela. Avise a família.',
  },
  {
    art: 'prize',
    tag: 'Open',
    title: 'Prêmio em dinheiro garantido',
    text: `No Open Masculino e no Open Feminino o prêmio é garantido: ${OPEN_CASH_PRIZES[1]} para o 1º lugar, ${OPEN_CASH_PRIZES[2]} para o 2º e ${OPEN_CASH_PRIZES[3]} para o 3º.`,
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

/** Duplas na chave principal de cada categoria e vagas que o qualify do Open dá nela. */
export const MAIN_DRAW_TEAMS = 16;
export const QUALIFY_SPOTS = 4;
/** As vagas do Open que não vêm do qualify; a preferência nelas é das duplas de nível Open (dono, 03/12/2026). */
const OPEN_PREFERRED_SPOTS = MAIN_DRAW_TEAMS - QUALIFY_SPOTS;
const QUALIFY_DAY = 'sexta, 12/03';

export type DrawRuleKind = 'main' | 'qualify' | 'open-only';

export interface DrawRule {
  readonly kind: DrawRuleKind;
  readonly tag: string;
  /** O destaque do cartão, em letra grande. */
  readonly figure: string;
  readonly title: string;
  readonly text: string;
}

/** Quem entra na chave principal: o limite por categoria, o qualify e para quem ele vale. */
export const DRAW_RULES: readonly DrawRule[] = [
  {
    kind: 'main',
    tag: 'Evento principal',
    figure: String(MAIN_DRAW_TEAMS),
    title: 'duplas por categoria',
    text: `A chave principal de cada categoria tem no máximo ${MAIN_DRAW_TEAMS} duplas. É esse o tamanho do torneio no sábado.`,
  },
  {
    kind: 'qualify',
    tag: `Qualify · ${QUALIFY_DAY}`,
    figure: String(QUALIFY_SPOTS),
    title: 'vagas pelo qualify',
    text: `Se um Open tiver mais de ${MAIN_DRAW_TEAMS} duplas inscritas, o qualify acontece automaticamente e vale ${QUALIFY_SPOTS} vagas na chave principal. As outras ${OPEN_PREFERRED_SPOTS} vagas têm preferência para as duplas de nível Open.`,
  },
  {
    kind: 'open-only',
    tag: 'Para quem vale',
    figure: 'Open',
    title: 'Masculino e Feminino',
    text: 'O qualify vale apenas para o Open Masculino e o Open Feminino. Nos Iniciantes não tem qualify: lotou, abre lista de espera.',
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
const OPEN_PRIZE = `${OPEN_CASH_PRIZES[1]} · ${OPEN_CASH_PRIZES[2]} · ${OPEN_CASH_PRIZES[3]}, anel e medalhas`;
const INICIANTE_NOTE = 'Lotou? Abre lista de espera.';
const OPEN_NOTE = `Passou de ${MAIN_DRAW_TEAMS} duplas? Qualify na ${QUALIFY_DAY}, vale ${QUALIFY_SPOTS} vagas.`;

export const CATEGORIES: readonly Category[] = [
  { name: 'Iniciante', gender: 'Feminino', level: INICIANTE_LEVEL, prize: INICIANTE_PRIZE, note: INICIANTE_NOTE, open: false },
  { name: 'Iniciante', gender: 'Masculino', level: INICIANTE_LEVEL, prize: INICIANTE_PRIZE, note: INICIANTE_NOTE, open: false },
  { name: 'Open', gender: 'Feminino', level: OPEN_LEVEL, prize: OPEN_PRIZE, note: OPEN_NOTE, open: true },
  { name: 'Open', gender: 'Masculino', level: OPEN_LEVEL, prize: OPEN_PRIZE, note: OPEN_NOTE, open: true },
];

/** Dupla eliminatória: quem perde cai para a repescagem; a segunda derrota tira a dupla. */
export const FORMAT_STEPS: readonly string[] = ['Chave dos vencedores', 'Repescagem', 'Final'];

export interface ScheduleMoment {
  readonly day: 'Sábado';
  readonly time: string;
  readonly title: string;
  /** Linha de apoio embaixo do título; sem ela, o momento mostra só hora e título. */
  readonly note?: string;
  /** As finais na quadra central: ganham destaque e faíscas. */
  readonly final?: boolean;
}

/**
 * O dia do torneio, sábado 13/03 (horários do dono em 03/12/2026). A rolagem atravessa do
 * congresso técnico à resenha liberada. Só os horários que o dono deu: nada de fase intermediária inventada.
 */
export const SCHEDULE: readonly ScheduleMoment[] = [
  { day: 'Sábado', time: '07h30', title: 'Congresso técnico', note: 'Meia hora antes do primeiro saque.' },
  { day: 'Sábado', time: '08h00', title: 'Primeiro saque', note: `Dupla eliminatória nas ${GAME_COURTS} quadras de jogo.` },
  { day: 'Sábado', time: '17h30', title: 'Semifinais da chave dos vencedores' },
  { day: 'Sábado', time: '18h00', title: 'Finais', note: 'As quatro finais, ao vivo na quadra central. Depois, o pódio.', final: true },
  { day: 'Sábado', time: '19h00', title: 'Premiação e show ao vivo', note: 'Anéis, medalhas, confetes e espumante.' },
  { day: 'Sábado', time: '19h01', title: 'Resenha liberada' },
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
 * no plano; a seção reserva 4). Cada espaço sem marca sai como reservado. Quando uma cota fechar, a
 * marca entra em `SPONSORS`.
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

/**
 * Marcas confirmadas pelo dono em 02/12/2026: Fast Açaí e Gelo Mineral na cota Prata, CT Goiânia
 * Sports, Fast Salgados e Maximize Fisioterapia entre os apoiadores. Cada espaço mostra só o logo; o que a marca dá aos campeões fica em
 * PODIUM_GIFTS.
 */
export const SPONSORS: readonly Sponsor[] = [
  { tier: 'Prata', name: 'Fast Açaí', logo: 'img/patrocinadores/fast-acai.webp' },
  { tier: 'Prata', name: 'Gelo Mineral', logo: 'img/patrocinadores/gelo-mineral.webp' },
  { tier: 'Apoio', name: 'CT Goiânia Sports', logo: 'img/patrocinadores/ct-goiania-sports.webp' },
  { tier: 'Apoio', name: 'Fast Salgados', logo: 'img/patrocinadores/fast-salgados.webp' },
  { tier: 'Apoio', name: 'Maximize Fisioterapia', logo: 'img/patrocinadores/maximize-fisioterapia.webp' },
];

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

export type KitIcon = 'jersey' | 'towel' | 'gel' | 'acai' | 'gift';

export interface KitItem {
  readonly icon: KitIcon;
  readonly name: string;
  readonly text: string;
  /** Foto do item em `public/`. Sem foto, o cartão mostra o desenho de traço do ícone. */
  readonly photo?: string;
}

/**
 * O kit do atleta, como o dono definiu em 01/12/2026: uniforme, toalha personalizada, Carbogel e
 * brindes dos patrocinadores. Em 02/12 entrou o tubo de açaí da Fast Açaí, o único item com marca e
 * com foto (a do produto, enviada pelo dono). Em 03/12 o dono tirou o cartão da pulseira. Sem
 * quantidade, tamanho, valor nem marca de patrocinador: nada disso está definido, e os brindes
 * ficam genéricos de propósito.
 */
export const KIT_ITEMS: readonly KitItem[] = [
  { icon: 'jersey', name: 'Uniforme', text: 'As duas peças do uniforme do torneio, com o seu nome e o seu número.' },
  { icon: 'towel', name: 'Toalha personalizada', text: 'Para levar para a areia no dia do torneio.' },
  { icon: 'gel', name: 'Carbogel', text: 'Energia à mão entre um jogo e outro.' },
  {
    icon: 'acai',
    name: 'Açaí no tubo',
    text: 'Um tubo de açaí da Fast Açaí.',
    photo: 'img/patrocinadores/fast-acai-tubo.webp',
  },
  { icon: 'gift', name: 'Brindes dos patrocinadores', text: 'Alguns brindes das marcas que apoiam o torneio.' },
];

/** Retirada do kit, como está no plano do torneio. */
export const KIT_PICKUP: readonly { readonly day: string; readonly time: string }[] = [
  { day: 'Sexta, 12/03', time: 'das 16h às 20h' },
  { day: 'Sábado, 13/03', time: 'a partir das 6h30' },
];

/**
 * O que o atleta encontra na quadra, fora do kit (decisão do dono em 02/12/2026). Vira uma linha
 * abaixo da retirada do kit; um item novo é mais uma linha aqui.
 */
export const COURT_PERKS: readonly { readonly title: string; readonly text: string }[] = [
  { title: 'Água', text: 'Para os atletas, em todas as quadras.' },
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
const CT_GOIANIA: Partner = { name: 'CT Goiânia Sports' };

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
  /** Quem oferece. Sem parceiro, é prêmio do próprio torneio. */
  readonly partner?: Partner;
  /** Categoria em que vale, quando não é para todas. */
  readonly scope?: string;
}

/**
 * O que cada degrau do pódio leva (decisões do dono em 02/12/2026): o prêmio em dinheiro do Open
 * e os brindes dos parceiros (Maximize Fisioterapia nos três degraus; CT Goiânia Sports, apoiador,
 * só para os campeões). Para incluir outro, basta mais uma linha com o lugar do pódio: a
 * seção empilha os vales de cada degrau, na ordem daqui. Em quais categorias os brindes dos parceiros
 * valem, e se prêmio e brinde são por atleta ou por dupla, não foi definido: a página não diz.
 */
export const PODIUM_GIFTS: readonly PodiumGift[] = [
  { place: 1, value: OPEN_CASH_PRIZES[1], caption: 'em dinheiro', text: 'Prêmio do Open para o 1º lugar.', scope: 'Open' },
  { place: 2, value: OPEN_CASH_PRIZES[2], caption: 'em dinheiro', text: 'Prêmio do Open para o 2º lugar.', scope: 'Open' },
  { place: 3, value: OPEN_CASH_PRIZES[3], caption: 'em dinheiro', text: 'Prêmio do Open para o 3º lugar.', scope: 'Open' },
  { place: 1, value: 'Grátis', caption: 'uma sessão', text: 'Uma sessão gratuita na Maximize Fisioterapia.', partner: MAXIMIZE },
  {
    place: 1,
    value: '1 mês',
    caption: 'de personal',
    text: '1 mês de treinamento personal de vôlei de praia no CT Goiânia Sports.',
    partner: CT_GOIANIA,
  },
  { place: 2, value: '50%', caption: 'de desconto', text: 'Voucher de 50% de desconto na sessão da Maximize Fisioterapia.', partner: MAXIMIZE },
  { place: 3, value: '30%', caption: 'de desconto', text: 'Voucher de 30% de desconto na sessão da Maximize Fisioterapia.', partner: MAXIMIZE },
];

export function podiumGiftsFor(place: PodiumPlace, gifts: readonly PodiumGift[]): readonly PodiumGift[] {
  return gifts.filter((gift) => gift.place === place);
}

export interface PodiumBonus {
  /** Categoria em que vale. */
  readonly scope: string;
  readonly headline: string;
  readonly text: string;
}

/**
 * O que vale para o pódio inteiro de uma categoria, do 1º ao 3º lugar (decisão do dono em
 * 02/12/2026). Vira uma faixa abaixo dos degraus; um bônus novo é mais uma linha.
 */
export const PODIUM_BONUSES: readonly PodiumBonus[] = [
  {
    scope: 'Iniciante',
    headline: 'Inscrição isenta na próxima etapa',
    text: 'Todos os pódios da categoria Iniciante têm inscrição isenta na próxima etapa.',
  },
];

export type ExtraKind = 'draw' | 'show' | 'gift' | 'ranking';

/** Rótulo de cada tipo; o desenho do cartão também sai do tipo. */
export const EXTRA_KIND_LABEL: Readonly<Record<ExtraKind, string>> = {
  draw: 'Sorteio',
  show: 'Atração',
  gift: 'Brinde',
  ranking: 'Ranking',
};

export interface Extra {
  readonly kind: ExtraKind;
  /** A chamada em letras grandes: o prêmio, o nome da atração, o brinde. */
  readonly headline: string;
  readonly text: string;
  /** Quem oferece. Sem parceiro, é do próprio torneio. */
  readonly partner?: Partner;
}

/**
 * Sorteios, atrações e brindes fora da quadra (decisões do dono em 02/12/2026). Um item novo é
 * mais uma linha aqui. Dia, horário e quem concorre ao sorteio ainda não foram definidos, nem
 * qual ranking de equipes conta e como é o uniforme diferenciado.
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
  {
    kind: 'ranking',
    headline: 'Top 3',
    text: 'Os 3 primeiros colocados no ranking de equipes terão uniformes personalizados.',
  },
];
