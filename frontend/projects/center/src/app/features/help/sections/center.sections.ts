import type { HelpSection } from '../help-content';

/** Centro: locais, modalidades, equipe, avaliações e configurações. */
export const CENTER_SECTIONS: readonly HelpSection[] = [
  {
    id: 'locais',
    group: 'center',
    title: 'Locais e quadras',
    icon: 'pin',
    area: 'locations',
    path: 'locais',
    roles: 'Owner, Admin e quem tem “Configurações do centro” (só Owner e Admin editam)',
    summary: 'Onde as aulas acontecem: locais próprios (com quadras), arenas parceiras (com janela contratada) e endereços avulsos.',
    keywords: ['sede', 'arena parceira', 'endereco', 'quadra', 'manutencao', 'itinerante'],
    topics: [
      {
        id: 'tipos',
        title: 'Tipos de local',
        body: 'Próprio: o centro administra o espaço e as quadras. Parceiro: arena de terceiros, com janelas contratadas (dias e horários). Avulso: endereço usado em poucas aulas.',
      },
      {
        id: 'novo-local',
        title: 'Cadastrar local',
        body: 'Tipo, nome, endereço e notas para alunos. Parceiro pede janelas contratadas, quadras disponíveis e contato da arena. “Local principal do centro” aparece na busca e no perfil público.',
      },
      {
        id: 'quadras',
        title: 'Quadras e ocupação',
        body: 'Em local próprio, “Nova quadra” cadastra nome e descrição. A situação “Em manutenção” (com data) tira a quadra das sugestões de horário. A ocupação semanal é horas de aula ÷ 112 h (06h–22h, 7 dias).',
      },
      {
        id: 'semana-local',
        title: 'Semana por local',
        body: 'Grade semanal com a contagem de aulas por local, indicando trocas de local do professor.',
      },
      {
        id: 'arquivar-local',
        title: 'Arquivar local',
        body: 'Locais nunca são excluídos. Com turmas ou aulas futuras no local, escolha mover para outro local, manter as aulas já marcadas ou cancelá-las (gera reposição), e informe o motivo.',
      },
    ],
  },
  {
    id: 'modalidades',
    group: 'center',
    title: 'Modalidades e níveis',
    icon: 'flag',
    area: 'programs',
    path: 'modalidades',
    roles: 'Owner, Admin e quem tem “Configurações do centro” (só Owner e Admin editam)',
    summary: 'Modalidades que o centro ensina, com cor na agenda e níveis em ordem de progressão.',
    keywords: ['esporte', 'beach tennis', 'volei', 'futevolei', 'nivel', 'categoria'],
    topics: [
      {
        id: 'editar-modalidade',
        title: 'Criar ou editar modalidade',
        body: 'Escolha uma sugestão ou um nome livre, a cor na agenda e os níveis: adicione, reordene (↑ ↓), renomeie e remova. Nível usado por turma não pode ser renomeado nem removido.',
      },
      {
        id: 'remover-modalidade',
        title: 'Remover modalidade',
        body: 'Fica bloqueado se alguma turma usa a modalidade (inclusive encerradas e rascunhos) ou se existe plano exclusivo dela. Não dá para desfazer.',
      },
    ],
  },
  {
    id: 'equipe',
    group: 'center',
    title: 'Equipe',
    icon: 'users',
    area: 'members',
    path: 'equipe',
    roles: 'Owner e Admin (o Admin só gerencia Professor e Recepção)',
    summary: 'Professores, recepção e admins do centro, com convites e permissões por pessoa.',
    keywords: ['convidar', 'professor', 'funcionario', 'colaborador', 'revogar', 'permissoes'],
    topics: [
      {
        id: 'convidar',
        title: 'Convidar pessoa',
        body: 'Informe e-mail, nome, papel (Professor, Recepção ou Admin, este só pelo Owner) e modalidades. O professor precisa ter conta de atleta no app com aquele e-mail. Convites pendentes podem ser cancelados.',
      },
      {
        id: 'permissoes',
        title: 'Permissões por pessoa',
        body: 'No painel da pessoa, “Permissões neste centro” lista as 7 permissões. As que já vêm com o papel ficam travadas; as ligadas a mais aparecem como “Extra”.',
      },
      {
        id: 'revogar',
        title: 'Revogar acesso',
        body: '“Revogar” pede motivo e tem efeito imediato. Chamadas e histórico continuam com o centro.',
      },
    ],
  },
  {
    id: 'avaliacoes',
    group: 'center',
    title: 'Avaliações',
    icon: 'message',
    area: 'reviews',
    path: 'avaliacoes',
    roles: 'Owner e Admin',
    summary: 'Avaliações que os alunos fazem pelo app depois de cada treino com presença (aula, professor e centro), com chamados para responder.',
    keywords: ['nota', 'estrelas', 'feedback', 'reclamacao', 'chamado', 'satisfacao'],
    topics: [
      {
        id: 'medias',
        title: 'Médias e filtros',
        body: 'Média do centro (a partir de 3 avaliações), médias de aula, professor e centro e chamados abertos. Filtros Todas, Chamados abertos, Nota baixa e Com comentário, e filtro por professor.',
      },
      {
        id: 'responder',
        title: 'Responder chamado',
        body: 'Escreva a resposta ao aluno e use “Responder” ou “Responder e resolver”. Uma nova resposta substitui a anterior.',
      },
    ],
  },
  {
    id: 'configuracoes',
    group: 'center',
    title: 'Configurações',
    icon: 'gear',
    area: 'settings',
    path: 'configuracoes',
    roles: 'Owner, Admin e quem tem “Configurações do centro” (só Owner e Admin editam, nunca com o centro suspenso)',
    summary: 'Dados do centro, vitrine no app, políticas comerciais, trancar e cancelar, cobrança recorrente, captação, conta de recebimento, notificações e assinatura NexaGO.',
    keywords: ['ajustes', 'politicas', 'regras', 'preferencias'],
    topics: [
      {
        id: 'dados-centro',
        title: 'Dados do centro',
        body: 'Nome, razão social, CNPJ, contato, endereço, cidade, UF e fuso horário, com “Salvar alterações” e “Descartar”.',
      },
      {
        id: 'codigo-entrada',
        title: 'Código de entrada',
        body: 'O aluno entra no centro pelo app em Treinos › Adicionar › “Tenho um código”. “Gerar novo código” invalida o atual; “Desligar” desativa a entrada por código.',
      },
      {
        id: 'vitrine',
        title: 'Vitrine no app',
        body: 'Capa (JPG, PNG ou WebP até 5 MB), descrição e aula experimental: “Oferecer aula experimental”, valor (0 = grátis) e observação. A prévia mostra como aparece no app.',
      },
      {
        id: 'politicas',
        title: 'Políticas comerciais',
        body: 'Ativação da matrícula (após pagamento ou na confirmação), horas de reserva da vaga, regras de falta e de reposição (validade, aula cancelada, onde repor) e intervalo mínimo do professor entre locais. Valem para novos contratos; salvar pede motivo, que fica na auditoria.',
      },
      {
        id: 'politica-trancar',
        title: 'Regras de trancar e cancelar',
        body: 'Trancamento pelo app, limite por ano e mínimo por pausa, e se a vaga fica reservada ou liberada. Pausa por lesão com aprovação manual ou automática e exigência de alta médica. Cancelamento no fim do ciclo ou imediato, ofertas de retenção (trancar, trocar plano, desconto de 1 mês) e desistência. Lista de espera ligada ou desligada, com prazo para aceitar a vaga.',
      },
      {
        id: 'cobranca-recorrente',
        title: 'Cobrança recorrente',
        body: 'Pix mensal, dia de vencimento fixo (1 a 28) ou na data da matrícula, primeiro mês proporcional ou cheio, multa e juros por atraso, dias de atraso até a chamada mostrar pendência e o que fazer sem pagamento (suspender e liberar a vaga, ou só avisar). Vale para os próximos ciclos.',
      },
      {
        id: 'config-captacao',
        title: 'Captação',
        body: 'Experimentais por pessoa e por aula, avaliação obrigatória do professor, validade da proposta, página pública (link e QR), responsável por novos interessados (toda a recepção ou rodízio) e alerta de sem resposta (2h ou 24h).',
      },
      {
        id: 'conta-recebimento',
        title: 'Conta de recebimento',
        body: 'Só o Owner cria a conta (pessoa jurídica ou física) que recebe as mensalidades. Ela passa por análise (1 a 3 dias úteis após os documentos); “Atualizar situação” confere se ficou ativa. A taxa NexaGO sai descontada.',
      },
      {
        id: 'notificacoes',
        title: 'Notificações',
        body: 'Tabela de eventos (aulas, matrículas, cobrança e equipe) × quem recebe × canal. Alguns são obrigatórios. Defina o horário de silêncio (cancelamento e troca de local ou horário furam o silêncio), a antecedência do lembrete de aula e use “Enviar teste para mim”.',
      },
      {
        id: 'assinatura-nexago',
        title: 'Assinatura NexaGO',
        body: 'Plano, fatura em aberto, vencimento e tentativas de cobrança, além da situação do centro (Ativo, Pendente ou Suspenso). A cobrança da assinatura é feita pelo time NexaGO, fora do painel.',
      },
    ],
  },
];
