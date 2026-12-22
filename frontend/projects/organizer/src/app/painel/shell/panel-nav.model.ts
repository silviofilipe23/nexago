import type { FinanceiroReachStatus } from '../data/tournament-role';
import { showsFinanceiroMenuItem } from '../data/tournament-role';
import type { OrganizerTournament } from '../data/tournament.model';
import type { OgIconName } from '../ui/icon.component';

/**
 * Área de acesso de um item do menu (e da seção de documentação que o explica):
 * - `null`: todo organizador;
 * - `evento`: opera o evento (dono, gestor e administrador do evento; a mídia não);
 * - `transmissao`: qualquer pessoa da equipe do torneio, inclusive a mídia;
 * - `dinheiro`: dono ou gestor de ao menos um evento (o mesmo critério do item "Financeiro").
 */
export type OrganizerArea = 'evento' | 'transmissao' | 'dinheiro';

export interface OgNavEntry {
  label: string;
  icon: OgIconName;
  link: string;
  /** Prefixos de URL que marcam o item como ativo; vazio = só a URL exata do link. */
  matchPrefixes?: string[];
  area: OrganizerArea | null;
}

/** Documentação do painel: link fixo no rodapé do menu, em todo nível e para todo papel. */
export const HELP_ROUTE = '/painel/ajuda';

/** Menu do nível Geral (Portal). */
export function globalNav(opts: { plans: boolean; financeiro: boolean }): OgNavEntry[] {
  return [
    { label: 'Início', icon: 'home', link: '/painel/inicio', area: null },
    { label: 'Meus eventos', icon: 'trophy', link: '/painel/eventos', matchPrefixes: ['/painel/eventos', '/painel/ligas', '/painel/escadas'], area: null },
    // Os três wizards acendem "Criar evento", não "Meus eventos": chega-se neles por aqui,
    // e enquanto se cria alguma coisa é este o ramo em que se está.
    {
      label: 'Criar evento',
      icon: 'plus',
      link: '/painel/novo-evento',
      matchPrefixes: ['/painel/novo-evento', '/painel/novo-torneio', '/painel/nova-liga', '/painel/nova-etapa', '/painel/nova-escada'],
      area: null,
    },
    ...(opts.plans
      ? [{ label: 'Planos & Sponsors', icon: 'video' as OgIconName, link: '/painel/planos', matchPrefixes: ['/painel/planos'], area: null }]
      : []),
    ...(opts.financeiro ? [{ label: 'Financeiro', icon: 'cash' as OgIconName, link: '/painel/financeiro', area: 'dinheiro' as const }] : []),
    { label: 'Reputação', icon: 'star', link: '/painel/reputacao', area: null },
    { label: 'Links', icon: 'share', link: '/painel/links', area: null },
  ];
}

/** Menu do nível Liga. */
export function leagueNav(base: string): OgNavEntry[] {
  return [
    { label: 'Visão geral', icon: 'grid', link: base, area: 'evento' },
    { label: 'Etapas', icon: 'calendar', link: `${base}/etapas`, matchPrefixes: [`${base}/etapas`, `${base}/nova-etapa`], area: 'evento' },
    { label: 'Ranking', icon: 'trophy', link: `${base}/ranking`, area: 'evento' },
  ];
}

/** Menu do nível Torneio. Mídia só opera a transmissão: o guard já desvia as outras rotas. */
export function tournamentNav(base: string, opts: { onlyBroadcast: boolean; uniform: boolean; voting?: boolean }): OgNavEntry[] {
  const transmissao: OgNavEntry = { label: 'Transmissão', icon: 'broadcast', link: `${base}/transmissao`, area: 'transmissao' };
  if (opts.onlyBroadcast) return [transmissao];
  return [
    { label: 'Visão geral', icon: 'grid', link: base, area: 'evento' },
    { label: 'Inscrições', icon: 'users', link: `${base}/inscricoes`, area: 'evento' },
    // Só torneio com uniforme incluso — sem kit, a tela não teria o que consolidar.
    ...(opts.uniform ? [{ label: 'Uniformes', icon: 'shirt' as OgIconName, link: `${base}/uniformes`, area: 'evento' as const }] : []),
    { label: 'Agendamento', icon: 'calendar', link: `${base}/agendamento`, area: 'evento' },
    { label: 'Telão', icon: 'tv', link: `${base}/telao`, area: 'evento' },
    // Só com a flag da votação ligada e papel de dono/gestor (o chamador decide as duas coisas).
    ...(opts.voting ? [{ label: 'Destaque', icon: 'star' as OgIconName, link: `${base}/destaque`, area: 'evento' as const }] : []),
    transmissao,
    { label: 'Sorteio de brindes', icon: 'trophy', link: `${base}/brindes`, matchPrefixes: [`${base}/brindes`], area: 'evento' },
    { label: 'Comunicação', icon: 'mail', link: `${base}/comunicacao`, area: 'evento' },
    { label: 'Equipe', icon: 'team', link: `${base}/equipe`, area: 'evento' },
    { label: 'Avaliações', icon: 'star', link: `${base}/avaliacoes`, area: 'evento' },
  ];
}

/**
 * Menu do nível Categoria. `preBracket`: a chave ainda não existe (cabeças e sorteio);
 * `hasGroups`: a categoria tem fase de grupos. `kingOfBeach`: inscrição individual, sem sorteio
 * ao vivo, e as três fases (grupos inclusive) moram no Chaveamento.
 */
export function categoryNav(base: string, opts: { preBracket: boolean; hasGroups: boolean; kingOfBeach?: boolean }): OgNavEntry[] {
  const kingOfBeach = opts.kingOfBeach === true;
  return [
    { label: kingOfBeach ? 'Atletas' : 'Equipes', icon: 'users', link: `${base}/duplas`, area: 'evento' },
    ...(opts.preBracket
      ? [
          { label: kingOfBeach ? 'Gerar grupos' : 'Cabeças de chave', icon: 'flag' as OgIconName, link: `${base}/seeds`, area: 'evento' as const },
        ]
      : []),
    ...(opts.preBracket && !kingOfBeach
      ? [
          // Entre as cabeças e os grupos: é onde o sorteio cai na cronologia real
          // do organizador — depois de definir a força das duplas, antes de a chave existir.
          { label: 'Sorteio ao vivo', icon: 'tv' as OgIconName, link: `${base}/sorteio`, matchPrefixes: [`${base}/sorteio`], area: 'evento' as const },
        ]
      : []),
    ...(opts.hasGroups && !kingOfBeach ? [{ label: 'Grupos', icon: 'grid' as OgIconName, link: `${base}/grupos`, area: 'evento' as const }] : []),
    { label: 'Chaveamento', icon: 'bracket', link: `${base}/chave`, area: 'evento' },
    { label: 'Jogos & placares', icon: 'whistle', link: `${base}/jogos`, matchPrefixes: [`${base}/jogos`, `${base}/placar`, `${base}/ao-vivo`], area: 'evento' },
    { label: 'Agendamento', icon: 'calendar', link: `${base}/agendamento`, area: 'evento' },
    { label: 'Comunicação', icon: 'mail', link: `${base}/comunicacao`, area: 'evento' },
  ];
}

/**
 * Se a pessoa alcança a área, olhando os eventos dela. Falha ABERTO como o menu: com a
 * lista ainda desconhecida tudo vale. `evento` só fica de fora para quem é apenas mídia
 * nos eventos que tem (quem ainda não tem evento nenhum é organizador e pode criar um).
 */
export function canAccessOrganizerArea(
  area: OrganizerArea | null,
  status: FinanceiroReachStatus,
  tournaments: OrganizerTournament[],
): boolean {
  if (area === null || area === 'transmissao' || status === 'desconhecido') return true;
  if (area === 'dinheiro') return showsFinanceiroMenuItem(status, tournaments);
  return tournaments.length === 0 || tournaments.some((t) => t.myRole !== 'media');
}
