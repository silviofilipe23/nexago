import type { HelpSection } from '../help-content';

/** Primeiros passos: acesso ao portal e papéis da equipe do torneio. */
export const INICIO_SECTIONS: readonly HelpSection[] = [
  {
    id: 'acesso',
    group: 'inicio',
    title: 'Entrar e cadastrar-se como organizador',
    icon: 'logout',
    area: null,
    roles: 'Qualquer pessoa',
    summary: 'Como entrar no painel, criar a conta de organizador e recuperar a senha.',
    keywords: ['login', 'senha', 'cadastro', 'conta', 'google'],
    topics: [
      {
        id: 'entrar',
        title: 'Entrar no painel',
        body: 'Use e-mail e senha ou “Entrar com Google”. “Manter conectado” evita pedir login de novo neste navegador.',
      },
      {
        id: 'cadastro',
        title: 'Cadastrar como organizador',
        body: 'Informe nome completo, telefone, e-mail e senha (mínimo 8 caracteres) e clique em “Criar painel do organizador”. Torneios e ligas você cria depois, pelo painel.',
      },
      {
        id: 'senha',
        title: 'Esqueci a senha',
        body: 'Em “Esqueceu a senha?”, peça o link de redefinição. Ele expira em 1 hora e só funciona uma vez. Salvar a nova senha desconecta as outras sessões do painel.',
      },
      {
        id: 'notificacoes-navegador',
        title: 'Notificações no navegador',
        body: 'No primeiro acesso o navegador pergunta se pode mostrar notificações (inscrições, pagamentos, cancelamentos). Dá para ligar ou desligar depois em Configurações.',
      },
    ],
  },
  {
    id: 'papeis',
    group: 'inicio',
    title: 'Papéis da equipe do torneio',
    icon: 'team',
    area: null,
    roles: 'Dono, Gestor, Administrador do evento e Mídia',
    summary: 'Cada torneio tem uma equipe própria. O papel de cada pessoa decide o que ela vê no painel: o dinheiro fica com o dono e os gestores, e a mídia só opera a transmissão.',
    keywords: ['cargo', 'permissao', 'acesso', 'gestor', 'administrador', 'midia', 'mesario'],
    topics: [
      {
        id: 'dono',
        title: 'Dono',
        body: 'Quem criou o torneio. Pode tudo, inclusive sacar o dinheiro do evento e contratar um plano NexaGO.',
      },
      {
        id: 'gestor',
        title: 'Gestor',
        body: 'Opera inscrições, chaves, agenda e placar. Também vê o caixa, saca no Financeiro e gerencia a equipe do torneio.',
      },
      {
        id: 'administrador',
        title: 'Administrador do evento',
        body: 'Organiza o torneio inteiro, inclusive “Editar torneio”, mas não vê o caixa nem saca. Vê a equipe só para consulta.',
      },
      {
        id: 'midia',
        title: 'Mídia',
        body: 'Entra no portal com a própria conta, mas no torneio só alcança a tela Transmissão (overlays do OBS e live no app).',
      },
      {
        id: 'mesario',
        title: 'Mesário',
        body: 'Lança o placar das partidas fora do portal do organizador; não entra neste painel.',
      },
      {
        id: 'fora-do-cargo',
        title: '“Fora do seu cargo” nesta página',
        body: 'Seções marcadas assim são de telas que o seu papel nos eventos não alcança, por exemplo o Financeiro para quem é só administrador, ou as telas do torneio para quem é só mídia.',
      },
    ],
  },
];
