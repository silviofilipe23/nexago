import type { HelpSection } from '../help-content';
import { LEAGUE_BASE } from '../help-routes';

const EVENTOS = '/painel/eventos';
const where = (tela: string) => `Meus eventos › liga › ${tela}`;

/** Liga: visão geral, etapas e ranking do circuito. */
export const LIGA_SECTIONS: readonly HelpSection[] = [
  {
    id: 'liga-visao',
    group: 'liga',
    title: 'Visão geral da liga',
    icon: 'grid',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [LEAGUE_BASE],
    where: where('Visão geral'),
    roles: 'O organizador da liga',
    summary: 'Resumo da temporada: etapas publicadas, próxima etapa, inscritos, categorias e líderes do ranking.',
    keywords: ['liga', 'circuito', 'temporada', 'encerrar', 'cancelar liga'],
    topics: [
      {
        id: 'kpis-liga',
        title: 'Indicadores e líderes',
        body: 'Etapas publicadas, próxima etapa, inscritos na temporada e categorias, com os líderes do ranking (“Ver ranking”).',
      },
      {
        id: 'encerrar-temporada',
        title: 'Encerrar temporada',
        body: 'A liga sai do modo ativo e não aceita novas etapas; o ranking continua visível.',
      },
      {
        id: 'cancelar-liga',
        title: 'Cancelar liga',
        body: 'A liga sai do catálogo público; as etapas já publicadas ficam no histórico.',
      },
    ],
  },
  {
    id: 'liga-etapas',
    group: 'liga',
    title: 'Etapas',
    icon: 'calendar',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [`${LEAGUE_BASE}/etapas`],
    where: where('Etapas'),
    roles: 'O organizador da liga',
    summary: 'Todas as etapas do circuito com local, data, status, inscritos e qual é a Grande Final.',
    keywords: ['etapa', 'grande final', 'circuito'],
    topics: [
      {
        id: 'gerenciar-etapa',
        title: 'Gerenciar e definir etapas',
        body: '“Gerenciar” abre o torneio da etapa (inscrições, chaves e jogos ficam lá). Etapa ainda planejada tem “Definir” para informar local e data; “Adicionar etapa” cria uma nova.',
      },
    ],
  },
  {
    id: 'liga-ranking',
    group: 'liga',
    title: 'Ranking da liga',
    icon: 'trophy',
    area: 'evento',
    path: EVENTOS,
    menuRoutes: [`${LEAGUE_BASE}/ranking`],
    where: where('Ranking'),
    roles: 'O organizador da liga',
    summary: 'Pontos de cada atleta por etapa e o total já com o corte de etapas que contam.',
    keywords: ['pontos', 'classificacao', 'melhores etapas'],
    topics: [
      {
        id: 'como-soma',
        title: 'Como o total é calculado',
        body: 'Cada etapa mostra os pontos brutos pela colocação; o total aplica a regra da liga, por exemplo “4 melhores de 6 etapas”.',
      },
    ],
  },
];
