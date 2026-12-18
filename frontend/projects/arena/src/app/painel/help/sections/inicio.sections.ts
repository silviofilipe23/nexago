import type { HelpSection } from '../help-content';

/** Primeiros passos: acesso, cargos e a tela Início. */
export const INICIO_SECTIONS: readonly HelpSection[] = [
  {
    id: 'acesso',
    group: 'inicio',
    title: 'Entrar, cadastrar a arena e convites',
    icon: 'log-out',
    area: null,
    roles: 'Qualquer pessoa',
    summary: 'Como entrar no painel, cadastrar uma arena nova, recuperar a senha, aceitar um convite da equipe e trocar de arena.',
    keywords: ['login', 'senha', 'cadastro', 'conta', 'trocar arena'],
    topics: [
      {
        id: 'entrar',
        title: 'Entrar no painel',
        body: 'Em “Acesse sua arena.”, informe e-mail e senha da conta da arena. Quem ainda não tem arena usa “Cadastrar arena”.',
      },
      {
        id: 'cadastrar-arena',
        title: 'Cadastrar a arena',
        body: 'Informe nome da arena, CNPJ, cidade/UF, WhatsApp, e-mail e senha (mínimo 8 caracteres) e clique em “Criar painel da arena”. Quadras, preços e fotos você configura depois. A conta passa por uma verificação rápida antes de aparecer para os atletas no app.',
      },
      {
        id: 'recuperar-senha',
        title: 'Esqueci a senha',
        body: 'Em “Esqueceu a senha?”, informe o e-mail cadastrado. O link expira em 1 hora e só funciona uma vez; confira também o spam. Redefinir a senha desconecta as outras sessões do painel.',
      },
      {
        id: 'aceitar-convite',
        title: 'Aceitar convite da equipe',
        body: 'O link do convite pede para entrar ou criar uma conta. Ele precisa ser aberto com o mesmo e-mail que recebeu o convite; com outro e-mail, o convite continua valendo até ser aberto com o certo.',
      },
      {
        id: 'trocar-arena',
        title: 'Trocar de arena',
        body: 'Quem gerencia mais de uma arena escolhe qual abrir em “Qual arena você quer gerenciar?” e troca depois pelo link “Trocar arena”, abaixo do nome da arena no menu.',
      },
    ],
  },
  {
    id: 'cargos',
    group: 'inicio',
    title: 'Cargos e permissões da equipe',
    icon: 'team',
    area: null,
    roles: 'Dono, Gestor, Recepção, Financeiro e Manutenção',
    summary: 'O dono pode tudo. Os outros cargos acessam por área: algumas com edição, outras só para consulta. Áreas fora do cargo não aparecem no menu.',
    keywords: ['acesso', 'perfil', 'rbac', 'somente leitura', 'funcionario'],
    topics: [
      {
        id: 'gestor',
        title: 'Gestor',
        body: 'Opera a arena inteira: agenda, reservas, comandas, estoque, promoções, quadras, perfil, site e comunidade. Vê o financeiro sem poder alterá-lo.',
      },
      {
        id: 'recepcao',
        title: 'Recepção',
        body: 'Agenda, reservas, horários fixos, comandas e clubinho do balcão. Consulta o estoque, as avaliações, os seguidores e o ranking.',
      },
      {
        id: 'financeiro-cargo',
        title: 'Financeiro',
        body: 'Consulta financeiro, ocupação e comandas; cria e edita promoções, cupons, tipos de cliente e horários de pico.',
      },
      {
        id: 'manutencao',
        title: 'Manutenção',
        body: 'Quadras e estoque, sem acesso a dinheiro. Consulta a agenda.',
      },
      {
        id: 'somente-leitura',
        title: 'Telas somente leitura',
        body: 'Quando o cargo só consulta uma área, a tela abre, mas os botões de ação ficam desabilitados, às vezes com uma dica como “Seu cargo não permite criar reservas”. Só o dono acessa Equipe, saca dinheiro e configura os dados fiscais.',
      },
    ],
  },
  {
    id: 'inicio',
    group: 'inicio',
    title: 'Início',
    icon: 'home',
    area: null,
    path: '/painel',
    roles: 'Todos (faturamento só para quem vê o financeiro)',
    summary: 'Resumo do dia da arena: faturamento, reservas, torneios, avaliações e atalhos para as telas mais usadas.',
    keywords: ['resumo', 'dashboard', 'painel', 'home'],
    topics: [
      {
        id: 'indicadores',
        title: 'Indicadores do dia',
        body: 'Faturamento hoje (comparado à semana anterior), reservas hoje (e pendentes), torneios ativos com inscritos e avaliação média.',
      },
      {
        id: 'desempenho',
        title: 'Desempenho da operação',
        body: 'Gráfico dos últimos 7 dias com as abas Faturamento e Reservas.',
      },
      {
        id: 'listas-inicio',
        title: 'Reservas de hoje, torneios e avaliações',
        body: 'Lista as reservas do dia com status (“Ver agenda”), os torneios ativos (“Ver todos”) e as avaliações recentes dos atletas.',
      },
      {
        id: 'atalhos',
        title: 'Atalhos',
        body: 'Ver agenda, Avaliações, Nova promoção e Editar perfil.',
      },
    ],
  },
];
