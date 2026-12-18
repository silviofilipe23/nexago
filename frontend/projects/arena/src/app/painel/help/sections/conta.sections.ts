import type { HelpSection } from '../help-content';

/** Conta: perfil da arena, profissionais e equipe. */
export const CONTA_SECTIONS: readonly HelpSection[] = [
  {
    id: 'perfil',
    group: 'conta',
    title: 'Perfil da arena',
    icon: 'edit',
    area: 'perfil',
    path: '/painel/perfil',
    roles: 'Dono e Gestor; dados da empresa só o dono',
    summary: 'Como os atletas veem a arena no app: capa, logo, modalidades, comodidades, horário de funcionamento, endereço e contato. Abre pelo atalho “Editar perfil” do Início.',
    keywords: ['perfil', 'capa', 'logo', 'endereco', 'cnpj', 'comodidades', 'funcionamento'],
    topics: [
      {
        id: 'dados-basicos',
        title: 'Capa, logo e dados básicos',
        body: 'Capa (proporção ideal 24:9) e logo em JPG, PNG ou WebP, nome, descrição, esportes, superfícies, comodidades e formas de pagamento (Pix online e no local). Clique em “Salvar alterações”.',
      },
      {
        id: 'horario-funcionamento',
        title: 'Horário de funcionamento',
        body: 'Precisa de pelo menos uma quadra. Defina a duração dos horários (30 min, 1h ou 2h) e a semana padrão, aplicada a todas as quadras. Fora do horário, as quadras não aparecem disponíveis no app.',
      },
      {
        id: 'cadastro',
        title: 'Dados cadastrais e endereço',
        body: 'Os dados da empresa (CNPJ ou CPF, inscrição municipal, razão social) não aparecem no app e só o titular edita. O endereço aparece no app e posiciona a arena no mapa: sem endereço, a arena não aparece no mapa.',
      },
      {
        id: 'contatos',
        title: 'Contatos',
        body: 'Telefone e WhatsApp exibidos no perfil público.',
      },
    ],
  },
  {
    id: 'profissionais',
    group: 'conta',
    title: 'Profissionais',
    icon: 'person',
    area: 'perfil',
    path: '/painel/profissionais',
    roles: 'Dono e Gestor',
    summary: 'Vínculos de professores com a arena: convites, solicitações, permissões, desconto no aluguel, mensagens e comunicados.',
    keywords: ['professor', 'treinador', 'vinculo', 'convidar professor', 'comunicado'],
    topics: [
      {
        id: 'convidar-professor',
        title: 'Convidar professor',
        body: 'Busque a conta NexaGO do professor, escolha o tipo de vínculo e as permissões propostas e mande uma mensagem opcional. O convite expira em 7 dias e nenhuma permissão vale antes do aceite. Quem não tem conta cria no app e pede vínculo pela página da arena.',
      },
      {
        id: 'tipos-vinculo',
        title: 'Equipe da arena ou independente',
        body: '“Equipe da arena” integra a rede de professores da arena; “Independente” usa a estrutura para os próprios alunos. Nenhum dos dois dá acesso a financeiro, preços ou administração: só valem as permissões marcadas.',
      },
      {
        id: 'solicitacoes',
        title: 'Solicitações de vínculo',
        body: 'Professores podem pedir vínculo pela página da arena. Em “Analisar”, ajuste as permissões e aprove, rejeite (com motivo opcional) ou decida depois.',
      },
      {
        id: 'desconto-professor',
        title: 'Desconto no aluguel de quadra',
        body: 'No vínculo, defina um % de desconto para o dia todo ou só numa faixa de horário. Vale quando o professor reserva como professor, sobre o preço cheio, e não soma com promoção nem cupom (vale o menor).',
      },
      {
        id: 'suspender',
        title: 'Suspender ou encerrar',
        body: 'Suspender (com motivo enviado ao professor) desliga as permissões e tira o professor da página da arena; reative depois. Encerrar acaba com as permissões na hora e mantém o histórico.',
      },
      {
        id: 'comunicados',
        title: 'Comunicados e mensagens',
        body: '“Comunicados” envia aviso, agenda ou evento a todos os professores ativos ou a alguns, com notificação no app e contagem de leituras. Cada vínculo tem uma aba Mensagens, vista por toda a gestão.',
      },
    ],
  },
  {
    id: 'equipe',
    group: 'conta',
    title: 'Equipe',
    icon: 'team',
    area: 'owner',
    path: '/painel/equipe',
    roles: 'Só o dono',
    summary: 'Quem acessa o painel e com qual cargo: adicionar, convidar, trocar cargo e remover membros.',
    keywords: ['membro', 'funcionario', 'convidar', 'cargo', 'acesso', 'usuario'],
    topics: [
      {
        id: 'adicionar-membro',
        title: 'Adicionar membro',
        body: '“Adicionar membro” busca um atleta do NexaGO, que entra na equipe na hora, ou envia convite por e-mail (vários e-mails separados por vírgula). Escolha o cargo e confira o que ele acessa.',
        steps: ['Clique em “Adicionar membro”', 'Busque o atleta ou digite os e-mails', 'Escolha o cargo', 'Copie ou envie pelo WhatsApp o link dos convites pendentes'],
      },
      {
        id: 'gerenciar-membro',
        title: 'Trocar cargo e remover',
        body: 'Em “Gerenciar”: trocar cargo, remover membro ou cancelar convite. Quem é removido perde o acesso ao painel imediatamente.',
      },
    ],
  },
];
