import type { HelpSection } from '../help-content';
import { AULAS_SECTION } from './aulas.section';

/** Operação: agenda, chuva, reservas, horários fixos, planos de horário, clubinho, aulas e quadras. */
export const OPERACAO_SECTIONS: readonly HelpSection[] = [
  {
    id: 'agenda',
    group: 'operacao',
    title: 'Agenda de quadras',
    icon: 'calendar',
    area: 'agenda',
    path: '/painel/agenda',
    roles: 'Dono, Gestor e Recepção editam; Manutenção consulta',
    summary: 'Grade de ocupação das quadras por dia ou semana. Daqui você cria reservas e bloqueia ou desbloqueia horários.',
    keywords: ['calendario', 'grade', 'ocupacao', 'bloquear', 'horario'],
    topics: [
      {
        id: 'navegar',
        title: 'Navegar e filtrar',
        body: 'Use Hoje, dia anterior/próximo e o seletor de data, com as abas Dia e Semana. Filtre por Todas, Disponível, Reservado ou Bloqueado e por quadra.',
      },
      {
        id: 'status-horario',
        title: 'Status dos horários',
        body: 'Disponível, Confirmada, Pendente, Bloqueado, Manutenção e Aula, com a marca “Professor” nas reservas de professor. Clicar num horário reservado abre a reserva ou a aula.',
      },
      {
        id: 'nova-reserva',
        title: 'Criar reserva pelo balcão',
        body: '“Nova reserva” cria uma reserva da arena para pagamento no local: quadra, data, início e fim (hora cheia ou meia hora), atleta (quem já jogou aqui, atleta do NexaGO ou só o nome do cliente), valor e observação. Para mensalista, dá para descontar do banco de horas.',
        steps: ['Clique em “Nova reserva” ou num horário livre', 'Escolha quadra, data e horário', 'Busque o atleta ou digite o nome do cliente', 'Informe o valor e clique em “Criar reserva”'],
      },
      {
        id: 'bloquear',
        title: 'Bloquear ou desbloquear horário',
        body: 'Clique num horário livre e escolha bloquear, com a faixa “Até”, o motivo (Manutenção, Torneio, Evento privado, Aula, Outro) e uma nota. O horário some da busca e ninguém consegue reservar. Clicar num bloqueio oferece desbloquear.',
      },
      {
        id: 'por-horario',
        title: 'Agenda por horário (a arena define a quadra)',
        body: 'Quando a arena define a quadra, a Agenda abre na visão “Por horário”: cada horário mostra reservas, capacidade e vagas. Defina ou troque a quadra de cada reserva, marque Chegou/Faltou, arraste no quadro e use “Confirmar todas”. Com a revelação ligada, o atleta recebe aviso com a quadra.',
      },
    ],
  },
  {
    id: 'chuva',
    group: 'operacao',
    title: 'Chuva: modo chuva, política e solicitações',
    icon: 'alert-triangle',
    area: 'agenda',
    path: '/painel/agenda/chuva',
    roles: 'Dono, Gestor e Recepção ativam; Manutenção consulta',
    summary: 'Cancelamento por chuva sem custo para o atleta: a arena ativa o modo chuva, aprova pedidos ou deixa a previsão decidir. Nada sai do caixa; o atleta escolhe remarcar ou guardar crédito.',
    keywords: ['clima', 'tempo', 'temporal', 'cancelamento por chuva', 'credito', 'remarcar', 'reembolso'],
    topics: [
      {
        id: 'politica-clima',
        title: 'Política de clima',
        body: 'Ligue “Cancelamento por chuva sem custo” e defina as opções do atleta (remarcar em 15, 30 ou 60 dias; crédito com validade de 60, 90, 180 dias ou sem validade), quem aciona, o prazo para pedir, o crédito proporcional para chuva no meio do jogo e quais quadras entram (desmarque as cobertas).',
      },
      {
        id: 'quem-aciona',
        title: 'Quem aciona',
        body: '“A arena ativa o Modo chuva”, “O atleta solicita, a arena aprova” ou “Automático pela previsão” (Beta), que aprova sozinho quando a previsão passa de 70% e 2 mm/h.',
      },
      {
        id: 'ativar-modo-chuva',
        title: 'Ativar o modo chuva',
        body: 'Escolha o período na previsão por hora e as quadras, confira as reservas afetadas e o impacto, escreva a mensagem para os atletas (até 240 caracteres) e, se quiser, bloqueie novas reservas no período. Não dá para desfazer. Quem não escolher em 24h recebe o crédito automaticamente.',
        steps: ['Abra Agenda › “Modo chuva”', 'Selecione a hora inicial e a final e as quadras', 'Revise as reservas afetadas e a mensagem', 'Confirme em “Ativar o Modo chuva?”'],
      },
      {
        id: 'tratar-a-parte',
        title: 'Reservas tratadas à parte',
        body: 'Aulas, clubinho, horário fixo, reservas manuais, Pix pendente e reservas divididas aparecem marcadas como “Tratar à parte”. Reservas não pagas só são canceladas.',
      },
      {
        id: 'solicitacoes-clima',
        title: 'Solicitações dos atletas',
        body: 'Nas abas Pendentes, Aprovadas e Recusadas, veja a chuva registrada no horário e use “Aprovar e liberar” ou “Recusar” (motivo opcional). “Aprovar todas com chuva registrada” aprova em lote os pedidos com 2 mm/h ou mais.',
      },
      {
        id: 'creditos-clima',
        title: 'Créditos de clima',
        body: 'Em Financeiro › Créditos de clima ficam os créditos em aberto, usados, remarcações e os que vencem em 30 dias. O atleta recebe lembrete 7 dias antes de vencer; crédito expirado volta como receita.',
      },
    ],
  },
  {
    id: 'reservas',
    group: 'operacao',
    title: 'Reservas e check-in',
    icon: 'clock',
    area: 'agenda',
    path: '/painel/reservas',
    roles: 'Dono, Gestor e Recepção editam; Manutenção consulta',
    summary: 'Lista operacional das reservas com check-in, remarcação, troca de quadra, cancelamento e a política de cancelamento do atleta.',
    keywords: ['booking', 'aluguel', 'checkin', 'no-show', 'falta', 'story', 'estorno', 'reembolso'],
    topics: [
      {
        id: 'lista-reservas',
        title: 'Lista de reservas',
        body: 'Abas Hoje, Amanhã, Futuras e Passadas, com faturamento no período e recorrentes (mensalistas). Cada linha mostra cliente, quadra, horário, valor, check-in (Check-in feito, Confirmado, No-show, Pendente, Cancelado) e status.',
      },
      {
        id: 'detalhe-reserva',
        title: 'Detalhe da reserva',
        body: 'Mostra status, pagamento, presença, jogadores (com WhatsApp), linha do tempo, recado do atleta e a composição do pagamento (cupom, desconto de professor, preço por perfil, banco de horas, valor por jogador). “Copiar código” copia o #NXG da reserva.',
      },
      {
        id: 'acoes-reserva',
        title: 'Check-in, falta, quadra e cancelamento',
        body: '“Fazer check-in”, “Marcar falta”, “Definir quadra”/“Trocar quadra” e “Cancelar reserva” (pede motivo e permite “Desfazer” por 60 s). Ao trocar de quadra ou remarcar, o atleta recebe aviso.',
      },
      {
        id: 'remarcar',
        title: 'Remarcar reserva',
        body: 'Nova data em até 34 dias, com a mesma duração e o mesmo valor. Não vale para aula, plano de horário, horário fixo, clubinho, quem já fez check-in ou teve no-show, nem para reserva com escolha de chuva pendente.',
      },
      {
        id: 'story',
        title: 'Compartilhar no story',
        body: 'Gera a arte da reserva com fundo (capa da arena, sua foto, Brasa, Noite ou Areia), jogadores e modalidade opcionais. Use “Baixar PNG” ou “Compartilhar”.',
      },
      {
        id: 'politica-cancelamento',
        title: 'Política de cancelamento',
        body: 'Define o que o atleta recebe ao cancelar até 6h antes: estorno integral, estorno parcial (75, 50 ou 25%) ou crédito na arena. Vale para reservas feitas depois de salvar; depois de 6h o app não cancela. Horário fixo, aulas e reservas pagas na arena não passam por ela.',
      },
    ],
  },
  {
    id: 'horarios-fixos',
    group: 'operacao',
    title: 'Horários fixos',
    icon: 'repeat',
    area: 'agenda',
    path: '/painel/horarios-fixos',
    roles: 'Dono, Gestor e Recepção editam; Manutenção consulta',
    summary: 'Séries semanais de mensalistas: o mesmo horário e quadra toda semana, com cobrança mensal ou por ocorrência.',
    keywords: ['mensalista', 'recorrente', 'serie', 'semanal'],
    topics: [
      {
        id: 'novo-fixo',
        title: 'Novo horário fixo',
        body: 'Escolha quadra, dia da semana, início e fim, data de início e término, o mensalista (atleta cadastrado ou avulso), o valor por ocorrência e a forma de pagamento.',
      },
      {
        id: 'series',
        title: 'Pausar, retomar e encerrar',
        body: 'Na lista de séries ativas: Editar, Pausar, Retomar e Encerrar. Pausar libera as ocorrências futuras até retomar; encerrar cancela as futuras e mantém o histórico.',
      },
    ],
  },
  {
    id: 'planos-horario',
    group: 'operacao',
    title: 'Planos de horário',
    icon: 'bookmark',
    area: 'agenda',
    path: '/painel/planos-horario',
    roles: 'Dono, Gestor e Recepção editam; Manutenção consulta',
    summary: 'Venda de pacotes mensais de horário (fixo ou livre), com assinantes, cobrança, grade de ocupação e lista de espera.',
    keywords: ['assinatura', 'mensalidade', 'pacote de horas', 'assinante', 'fila', 'feriado'],
    topics: [
      {
        id: 'criar-plano-horario',
        title: 'Criar plano',
        body: 'Defina nome, horário livre ou fixo, vezes por semana, duração e as faixas (manhã, tarde, noite) por dia; quadras específicas ou “A arena define a quadra”; vagas; preço mensal e ciclos (mensal, trimestral, anual); formas de cobrança, desconto no Pix, vencimento e o que fazer no atraso. Publique para colocar à venda.',
      },
      {
        id: 'regras-plano',
        title: 'Regras do plano',
        body: 'Reposição de falta (no fixo), feriados (vira reposição ou joga normal), pausa para férias, dividir entre jogadores e chuva (segue a política de clima). Mudanças de preço valem na próxima renovação; arquivar tira o plano da vitrine e mantém os assinantes.',
      },
      {
        id: 'regras-gerais',
        title: 'Regras gerais e horário nobre',
        body: 'Defina o horário nobre e o limite dele para planos (50 a 90%), se a vaga é oferecida sozinha à lista de espera e a cobrança online (Pix ou cartão), que exige a chave Pix de repasse.',
      },
      {
        id: 'assinantes',
        title: 'Assinantes',
        body: 'Filtre Em dia, Atrasados, Pausados e Saindo e adicione assinantes (atleta NexaGO ou sem conta, com baixa manual). No detalhe: copiar link, registrar pagamento, cancelar mensalidade, trocar horário, pausar, dar reposição e encerrar o plano (a vaga vai para a lista de espera).',
      },
      {
        id: 'grade-espera',
        title: 'Grade e lista de espera',
        body: 'A grade mostra horários fixos, aulas, livres e filas, o limite usado no nobre e onde sobra espaço para criar plano. Na lista de espera, “Oferecer ao 1º” envia a vaga com prazo de 12, 24 ou 48h para responder.',
      },
      {
        id: 'feriado',
        title: 'Marcar feriado',
        body: '“Marcar feriado” cancela as ocorrências do dia; planos com “Feriado vira reposição” dão crédito aos assinantes.',
      },
    ],
  },
  {
    id: 'clubinho',
    group: 'operacao',
    title: 'Clubinho',
    icon: 'users',
    area: 'agenda',
    path: '/painel/clubinho',
    roles: 'Dono, Gestor e Recepção editam; Manutenção consulta',
    summary: 'Sessões abertas, semanais ou avulsas, com vagas por atleta, lista pública e pagamento por Pix antecipado ou na arena.',
    keywords: ['jogo aberto', 'open play', 'racha', 'sessao', 'lista'],
    topics: [
      {
        id: 'novo-clubinho',
        title: 'Criar clubinho',
        body: 'Nome, descrição, “Toda semana” ou “Dia específico”, horário, quadras, vagas por sessão, valor por atleta, prazo para cancelar e “Aceitar pagamento na arena”. Com Pix antecipado, o nome só entra na lista depois do pagamento e o estorno no prazo é automático. Taxa de 5%.',
      },
      {
        id: 'sessao',
        title: 'Gerenciar uma sessão',
        body: 'Veja confirmados, aguardando Pix, vagas e recebido. “Adicionar atleta” inclui alguém já confirmado (pagamento na arena), “Vagas” muda só esta data, “Pagou” confirma o pagamento na arena e × remove o atleta (o Pix é estornado).',
      },
      {
        id: 'cancelar-sessao',
        title: 'Cancelar sessão',
        body: 'Estorna os Pix automaticamente e envia o motivo na notificação. Não pode ser desfeito, mas dá para reativar ou cadastrar outra no mesmo horário.',
      },
      {
        id: 'pausar-clubinho',
        title: 'Pausar, editar e abrir em outro dia',
        body: 'No detalhe do clubinho: “Abrir em outro dia”, Pausar, Editar, Arquivar e Reativar. Mudar o horário atualiza as sessões futuras e avisa a lista. O Histórico mostra as sessões realizadas e canceladas.',
      },
    ],
  },
  AULAS_SECTION,
  {
    id: 'quadras',
    group: 'operacao',
    title: 'Quadras',
    icon: 'courts',
    area: 'quadras',
    path: '/painel/quadras',
    roles: 'Dono, Gestor e Manutenção',
    summary: 'Cadastro das quadras, preço por hora, manutenção, QR de check-in e como o atleta reserva (escolhe a quadra ou a arena define).',
    keywords: ['campo', 'manutencao', 'qr code', 'preco hora'],
    topics: [
      {
        id: 'nova-quadra',
        title: 'Cadastrar quadra',
        body: 'Nome, modalidades, preço por hora e status (Ativa ou Em manutenção). “Remover quadra” fica no formulário de edição.',
      },
      {
        id: 'qr-checkin',
        title: 'QR de check-in',
        body: 'Cada quadra tem um QR para o atleta fazer check-in: Imprimir, Baixar PNG ou Trocar código (invalida o código atual).',
      },
      {
        id: 'modo-reserva',
        title: 'Como o atleta reserva',
        body: '“O atleta escolhe a quadra” ou “A arena define a quadra”. No segundo modo, escolha as quadras da distribuição e o preço por esporte, e se a quadra é mostrada ao atleta antes da chegada ou se ele pode escolher, se quiser.',
      },
    ],
  },
];
