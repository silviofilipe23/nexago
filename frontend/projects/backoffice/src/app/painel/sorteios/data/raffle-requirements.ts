import { sportLabel } from '@nexago/sports';
import {
  AUTO_REQUIREMENT_KINDS,
  formatDate,
  type AutoRequirementKind,
  type DeclaredRequirementKind,
  type RaffleRequirement,
  type RequirementKind,
} from './raffle';

/** Nome curto de cada tipo, para o editor (o texto do atleta é `requirementLabel`). */
export const REQUIREMENT_KIND_TITLES: Record<RequirementKind, string> = {
  profile_complete: 'Cadastro completo',
  phone_verified: 'Telefone verificado',
  sport: 'Pratica o esporte',
  location: 'Mora em',
  min_tournaments: 'Jogou torneios pelo nexaGO',
  min_bookings: 'Reservou quadra pelo nexaGO',
  account_before: 'Conta criada até',
  gender: 'Gênero',
  follow: 'Seguir',
  post_tag: 'Postar e marcar',
  comment: 'Comentar no post',
  custom: 'Texto livre',
};

/** Explicação embaixo do tipo, no editor. */
export const REQUIREMENT_KIND_HINTS: Partial<Record<RequirementKind, string>> = {
  profile_complete: 'Cadastro do app concluído (foto, telefone, cidade).',
  phone_verified: 'Telefone confirmado por SMS.',
  sport: 'Basta jogar um dos esportes marcados.',
  location: 'UF obrigatória; cidade opcional.',
  min_tournaments: 'Inscrição paga, fora da lista de espera.',
  min_bookings: 'Reservas de quadra feitas pelo nexaGO.',
  account_before: 'Evita conta nova só para o sorteio.',
  gender: 'Confere o gênero do cadastro. Quem não informou fica de fora.',
  follow: 'O atleta declara que segue; a equipe confere na entrega.',
  post_tag: 'O atleta declara que postou e marcou.',
  comment: 'O atleta declara que comentou no post.',
  custom: 'Qualquer outra condição, que o atleta declara.',
};

export function isAutoKind(kind: RequirementKind): kind is AutoRequirementKind {
  return (AUTO_REQUIREMENT_KINDS as readonly string[]).includes(kind);
}

export function isDeclaredKind(kind: RequirementKind): kind is DeclaredRequirementKind {
  return !isAutoKind(kind);
}

/** "a", "a ou b", "a, b ou c". */
export function joinWithOr(items: readonly string[]): string {
  if (items.length <= 1) return items[0] ?? '';
  return `${items.slice(0, -1).join(', ')} ou ${items[items.length - 1]}`;
}

function lowerFirst(text: string): string {
  return text.charAt(0).toLowerCase() + text.slice(1);
}

function plural(n: number, one: string, many: string): string {
  return `${n} ${n === 1 ? one : many}`;
}

type RequirementText = Pick<
  RaffleRequirement,
  'kind' | 'sports' | 'state' | 'city' | 'min' | 'beforeMs' | 'handle' | 'url' | 'text' | 'gender'
>;

/** Texto do requisito para o atleta (tabela "Rótulos" do contrato, igual nos três clientes). */
export function requirementLabel(r: RequirementText): string {
  switch (r.kind) {
    case 'profile_complete':
      return 'Ter cadastro completo no nexaGO';
    case 'phone_verified':
      return 'Ter o telefone verificado';
    case 'sport': {
      const names = (r.sports ?? []).map((code) => lowerFirst(sportLabel(code) ?? code));
      return `Jogar ${joinWithOr(names)}`.trim();
    }
    case 'location':
      return r.city ? `Morar em ${r.city}/${r.state ?? ''}` : `Morar no ${r.state ?? ''}`;
    case 'min_tournaments': {
      const n = r.min ?? 1;
      return `Ter jogado ${plural(n, 'torneio', 'torneios')} pelo nexaGO`;
    }
    case 'min_bookings': {
      const n = r.min ?? 1;
      return `Ter feito ${plural(n, 'reserva', 'reservas')} de quadra pelo nexaGO`;
    }
    case 'account_before':
      return `Ter conta no nexaGO criada até ${formatDate(r.beforeMs)}`;
    case 'gender':
      if (r.gender === 'F') return 'Ser do gênero feminino no cadastro';
      return r.gender === 'M' ? 'Ser do gênero masculino no cadastro' : 'Ter o gênero informado no cadastro';
    case 'follow':
      return `Seguir ${r.handle ?? ''}`.trim();
    case 'post_tag':
      return `Postar e marcar ${r.handle ?? ''}`.trim();
    case 'comment':
      return `Comentar no post (${r.url ?? ''})`;
    case 'custom':
      return r.text ?? '';
  }
}
