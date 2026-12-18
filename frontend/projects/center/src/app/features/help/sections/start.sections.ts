import type { HelpSection } from '../help-content';

/** Primeiros passos: conta, centros, ativação, papéis e situações do centro. */
export const START_SECTIONS: readonly HelpSection[] = [
  {
    id: 'conta',
    group: 'start',
    title: 'Entrar e criar conta',
    icon: 'lock',
    area: null,
    roles: 'Qualquer pessoa',
    summary: 'O portal usa a mesma conta NexaGO dos torneios e do app. Primeiro você cria a conta; depois cadastra um centro ou aceita um convite.',
    keywords: ['login', 'senha', 'acesso', 'google', 'cadastro'],
    topics: [
      {
        id: 'entrar',
        title: 'Entrar no portal',
        body: 'Em “Acesse seu centro.”, informe e-mail e senha ou use “Continuar com Google”. Quem ainda não tem conta usa “Criar conta e cadastrar centro”.',
      },
      {
        id: 'criar-conta',
        title: 'Criar conta',
        body: 'Informe nome completo, e-mail e senha (o medidor mostra a força da senha) ou cadastre-se com Google.',
      },
      {
        id: 'recuperar-senha',
        title: 'Esqueci a senha',
        body: 'Em “Esqueceu a senha?”, informe o e-mail para receber o link de redefinição. O link expira em 1 hora e só funciona uma vez. Redefinir a senha desconecta as outras sessões ativas.',
        steps: ['Clique em “Esqueceu a senha?” na tela de entrada', 'Informe o e-mail e confira a caixa de entrada (dá para reenviar)', 'Abra o link e defina a nova senha duas vezes'],
      },
    ],
  },
  {
    id: 'centros',
    group: 'start',
    title: 'Seus centros e convites',
    icon: 'swap',
    area: null,
    roles: 'Qualquer usuário logado',
    summary: 'Depois de entrar, você escolhe o centro, aceita convites da equipe ou cadastra um centro novo. Quem tem um único centro e nenhum convite entra direto no Dashboard.',
    keywords: ['convite', 'trocar centro', 'vinculo', 'multiplos centros'],
    topics: [
      {
        id: 'aceitar-convite',
        title: 'Aceitar um convite',
        body: 'Cada convite mostra centro, quem convidou e papel, com “Aceitar” e “Recusar”. Para aceitar é preciso ter o e-mail confirmado: use “Enviar link de confirmação” e depois “Já confirmei”.',
      },
      {
        id: 'trocar-centro',
        title: 'Trocar de centro',
        body: 'O seletor no topo do menu lateral lista todos os seus vínculos. Cada centro tem papel e permissões próprios; ao trocar, agenda, alunos e financeiro passam a mostrar só os dados do centro escolhido. Ali ficam também “Todos os centros” e “Cadastrar novo centro”.',
      },
      {
        id: 'sem-centro',
        title: 'Não tenho nenhum centro',
        body: 'O acesso a um centro é por convite. Peça ao owner para convidar o e-mail da sua conta, ou cadastre o seu próprio centro.',
      },
      {
        id: 'sair',
        title: 'Sair do portal',
        body: 'O botão “Sair” fica no rodapé do menu lateral, ao lado do seu nome e papel.',
      },
    ],
  },
  {
    id: 'novo-centro',
    group: 'start',
    title: 'Cadastrar um centro',
    icon: 'plus',
    area: null,
    roles: 'Qualquer usuário logado (quem cadastra vira Owner)',
    summary: 'Cria um centro novo. Ele nasce pendente de ativação e quem cadastrou vira Owner.',
    keywords: ['criar centro', 'novo ct', 'cnpj'],
    topics: [
      {
        id: 'dados',
        title: 'Dados do centro',
        body: 'Nome, razão social, CNPJ (validado), e-mail, telefone, cidade, UF e endereço (opcional).',
      },
      {
        id: 'onde',
        title: 'Onde as aulas acontecem',
        body: '“Sede própria” pede o nome da sede e usa o endereço informado. “Itinerante” é para quem não tem sede e dá aula em arenas parceiras.',
      },
      {
        id: 'modalidades-iniciais',
        title: 'Modalidades iniciais',
        body: 'Escolha pelo menos uma modalidade. Cada uma nasce com os níveis Iniciante, Intermediário e Avançado, que você ajusta depois em Modalidades e níveis.',
      },
      {
        id: 'quem-paga',
        title: 'Quem paga quem',
        body: 'A mensalidade dos alunos vai para a conta do centro. A assinatura NexaGO é um contrato separado, entre o centro e a NexaGO.',
      },
    ],
  },
  {
    id: 'ativacao',
    group: 'start',
    title: 'Ativar o centro',
    icon: 'check',
    area: 'settings',
    path: 'ativacao',
    roles: 'Quem acessa Configurações; as ações são do Owner e do Admin',
    summary: 'Checklist com progresso até o centro ficar ativo. Enquanto está pendente, dá para convidar a equipe e montar turmas e planos; matrículas e cobranças liberam depois da ativação.',
    keywords: ['pendente', 'liberar', 'checklist', 'passos'],
    topics: [
      {
        id: 'passos',
        title: 'Passos da ativação',
        body: 'Os botões “Completar” e “Editar” levam à tela de cada passo.',
        steps: [
          'Dados do centro: nome, CNPJ, contato e endereço',
          'Responsável principal com e-mail verificado (“Reenviar verificação” e “Já verifiquei”)',
          'Pelo menos uma modalidade',
          'Políticas comerciais',
          'Conta de recebimento',
          'Assinatura NexaGO, liberada pelo time NexaGO',
        ],
      },
      {
        id: 'solicitar',
        title: 'Solicitar ativação',
        body: 'Concluídos os quatro primeiros passos, aparece “Solicitar ativação”. Depois disso a tela mostra a data do pedido até o time NexaGO ativar o centro.',
      },
      {
        id: 'faixa-pendente',
        title: 'Faixa “Centro pendente de ativação”',
        body: 'Faixa laranja exibida em todas as telas enquanto o centro não é ativado. Para o gestor, ela traz o botão “Ver passos”.',
      },
    ],
  },
  {
    id: 'papeis',
    group: 'start',
    title: 'Papéis e permissões',
    icon: 'shield',
    area: null,
    roles: 'Owner, Admin, Professor e Recepção',
    summary: 'Cada pessoa tem um papel por centro. O papel define o que aparece no menu; permissões extras, ligadas na tela Equipe, abrem outras áreas.',
    keywords: ['rbac', 'acesso', 'perfil', 'owner', 'admin', 'recepcao', 'professor', 'permissao extra'],
    topics: [
      {
        id: 'owner-admin',
        title: 'Owner e Admin',
        body: 'Veem e gerem todo o centro: turmas, planos, cobranças, equipe, avaliações e configurações. O Owner gerencia todos menos outro Owner; o Admin só gerencia Professor e Recepção. Só o Owner convida Admin, cria a conta de recebimento e liga a automação dos repasses.',
      },
      {
        id: 'recepcao',
        title: 'Recepção',
        body: 'Dashboard, Agenda, Turmas, Matrículas, Captação, Experimentais, Alunos, Trancar e cancelar, Contratos e Planos. Já vem com “Ver matrículas das suas turmas” e “Matricular alunos”.',
      },
      {
        id: 'professor',
        title: 'Professor',
        body: 'Dashboard, Agenda, Turmas, Alunos e Meus repasses. Já vem com “Ver e editar turmas atribuídas” e “Registrar e corrigir chamada”.',
      },
      {
        id: 'extras',
        title: 'O que cada permissão extra abre',
        body: 'Uma permissão extra abre a área, mas várias ações de escrita continuam só com Owner e Admin. Avaliações e Equipe nunca abrem por permissão extra.',
        steps: [
          '“Ver matrículas das suas turmas”: Matrículas e Trancar e cancelar',
          '“Matricular alunos”: Matrículas, Captação, Experimentais e Contratos',
          '“Ver cobranças e pagamentos”: Financeiro, Assinaturas, Repasses e Relatórios',
          '“Editar planos e preços”: Planos e pacotes',
          '“Configurações do centro”: Configurações, Modalidades e níveis e Locais',
        ],
      },
      {
        id: 'acesso-negado',
        title: 'Acesso negado',
        body: 'Ao abrir uma área fora do seu papel, o portal mostra que você não tem permissão e registra a tentativa. Se você é gestor em outro centro, aparece o atalho para voltar a ele.',
      },
    ],
  },
  {
    id: 'situacao',
    group: 'start',
    title: 'Situação do centro e avisos do menu',
    icon: 'alert',
    area: null,
    roles: 'Todos',
    summary: 'Faixas no topo das telas mostram se o centro está pendente ou suspenso, e contadores no menu apontam o que precisa de atenção.',
    keywords: ['suspenso', 'somente leitura', 'bloqueado', 'badge', 'contador', 'revogado'],
    topics: [
      {
        id: 'suspenso',
        title: 'Centro suspenso · somente leitura',
        body: 'Faixa vermelha quando a assinatura NexaGO está em atraso. Novas matrículas, cobranças e chamadas ficam bloqueadas; consultar histórico, relatórios e exportar continuam liberados. Nenhum histórico é apagado, e ao regularizar o centro volta a ficar ativo.',
      },
      {
        id: 'badges',
        title: 'Contadores no menu',
        body: 'Matrículas conta alunos na lista de espera e reservas de vaga vencidas. Financeiro conta pagamentos aguardando confirmação há mais de 2h. Trancar e cancelar conta pedidos para revisar.',
      },
      {
        id: 'revogado',
        title: 'Acesso revogado',
        body: 'Quando o owner revoga seu vínculo, o centro deixa de abrir para você. Chamadas e registros que você fez continuam com o centro. Se foi engano, peça um novo convite.',
      },
    ],
  },
];
