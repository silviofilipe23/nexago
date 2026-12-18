import type { HelpSection } from '../help-content';

/** Público: site, links, avaliações, seguidores, ranking e torneios. */
export const PUBLICO_SECTIONS: readonly HelpSection[] = [
  {
    id: 'meu-site',
    group: 'publico',
    title: 'Meu site',
    icon: 'image',
    area: 'site',
    path: '/painel/meu-site',
    roles: 'Dono e Gestor',
    summary: 'Monte e publique a página pública da arena, com endereço próprio, tema, fotos, planos, perguntas e dados ao vivo do NexaGO.',
    keywords: ['pagina', 'site', 'landing', 'publicar', 'endereco'],
    topics: [
      {
        id: 'endereco',
        title: 'Endereço e tema',
        body: 'O endereço usa só letras minúsculas, números e hífen. Mudar o endereço quebra os links já compartilhados. A cor de destaque vale para botões, links e destaques.',
      },
      {
        id: 'secoes-site',
        title: 'Seções editáveis',
        body: 'Hero (título, subtítulo, imagem de fundo e botão), Sobre a arena, Galeria (até 8 fotos), Planos (até 4), Perguntas frequentes (até 8) e Contato. Cada seção tem “Mostrar seção”.',
      },
      {
        id: 'dados-ao-vivo',
        title: 'Dados ao vivo',
        body: 'Horários (da agenda), torneios sediados na arena e avaliações se atualizam sozinhos, sem republicar.',
      },
      {
        id: 'publicar',
        title: 'Rascunho e publicação',
        body: '“Salvar rascunho” guarda o progresso sem mudar o site no ar; as alterações só vão ao ar em “Publicar”. A lateral tem prévia, Copiar link, Ver site e Despublicar.',
      },
    ],
  },
  {
    id: 'links',
    group: 'publico',
    title: 'Links (link na bio)',
    icon: 'share',
    area: 'site',
    path: '/painel/links',
    roles: 'Dono e Gestor',
    summary: 'Página pública de links para a bio do Instagram, o WhatsApp e os cartazes da arena.',
    keywords: ['instagram', 'bio', 'linktree', 'pagina de links'],
    topics: [
      {
        id: 'criar-pagina',
        title: 'Criar e configurar a página',
        body: '“Criar página” e depois “Configurar página”: endereço público, nome, arroba, bio e destaques. Desligar “Página publicada” tira a página do ar sem apagar os links.',
      },
      {
        id: 'seus-links',
        title: 'Adicionar e ordenar links',
        body: 'Use os atalhos (Reservar quadra, WhatsApp, Instagram, Como chegar) ou “Novo link” com título, descrição, destino e ícone. Arraste para reordenar. “Destaque” vira um cartão no topo (um por página) e “Ao vivo” mostra o selo LIVE.',
      },
      {
        id: 'cliques',
        title: 'Visitas e cliques',
        body: 'Veja as visitas na página, os cliques nos links, o mais clicado e os cliques de cada link em 30 dias.',
      },
    ],
  },
  {
    id: 'avaliacoes',
    group: 'publico',
    title: 'Avaliações',
    icon: 'star',
    area: 'comunidade',
    path: '/painel/avaliacoes',
    roles: 'Dono e Gestor respondem; Recepção e Financeiro consultam',
    summary: 'Notas e comentários dos atletas depois de cada reserva, com resposta pública da arena.',
    keywords: ['nota', 'estrelas', 'comentario', 'responder', 'reputacao'],
    topics: [
      {
        id: 'indicadores-avaliacao',
        title: 'Indicadores e filtros',
        body: 'Nota média, total de avaliações, % respondidas e negativas pendentes. Filtre Pendentes, Respondidas, Negativas (2 estrelas ou menos) e Todas.',
      },
      {
        id: 'responder',
        title: 'Responder avaliação',
        body: '“Responder” abre o campo de resposta (5 a 300 caracteres). Avaliações respondidas mostram “Sua resposta”, que dá para editar. Responda primeiro as negativas.',
      },
    ],
  },
  {
    id: 'seguidores',
    group: 'publico',
    title: 'Seguidores',
    icon: 'users',
    area: 'comunidade',
    path: '/painel/seguidores',
    roles: 'Dono, Gestor, Recepção e Financeiro (consulta)',
    summary: 'Atletas que seguem a arena no app, com os novos dos últimos 7 dias.',
    keywords: ['seguir', 'fas', 'comunidade'],
    topics: [
      {
        id: 'lista-seguidores',
        title: 'Lista de seguidores',
        body: 'Total de seguidores, novos nos últimos 7 dias e a lista com a data em que cada atleta começou a seguir.',
      },
    ],
  },
  {
    id: 'ranking',
    group: 'publico',
    title: 'Ranking de clientes',
    icon: 'ranking',
    area: 'comunidade',
    path: '/painel/ranking',
    roles: 'Dono, Gestor, Recepção e Financeiro (consulta)',
    summary: 'Clientes que mais jogam e mais gastam na arena, com pódio e histórico de cada um.',
    keywords: ['melhores clientes', 'fidelidade', 'top', 'gasto'],
    topics: [
      {
        id: 'pontuacao',
        title: 'Como a pontuação é calculada',
        body: 'Média entre jogos e gasto total, cada um comparado ao maior valor da arena. Ordene por jogos + gasto, maior gasto ou nome.',
      },
      {
        id: 'historico-cliente',
        title: 'Histórico do cliente',
        body: 'Clique no cliente para ver desde quando joga, jogos concluídos, gasto total, comparecimento e o histórico de reservas na arena.',
      },
    ],
  },
  {
    id: 'torneios',
    group: 'publico',
    title: 'Torneios e ligas',
    icon: 'trophy',
    area: 'torneios',
    path: '/painel/torneios',
    roles: 'Dono; Gestor consulta',
    summary: 'Consulta das competições sediadas na arena. Abre pelo “Ver todos” dos torneios no Início.',
    keywords: ['campeonato', 'etapa', 'liga', 'inscritos'],
    topics: [
      {
        id: 'torneios-lista',
        title: 'Torneios ativos e encerrados',
        body: 'Torneios ativos, inscritos e arrecadado no ano, com cada torneio mostrando status, esporte, data, inscritos e arrecadado. As ligas com etapa na arena aparecem à parte. A criação de torneios é feita pelo organizador.',
      },
    ],
  },
];
