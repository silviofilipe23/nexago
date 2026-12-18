import type { HelpSection } from '../help-content';

/** Comercial: contratos, planos, cobranças, assinaturas, repasses e relatórios. */
export const COMMERCIAL_SECTIONS: readonly HelpSection[] = [
  {
    id: 'contratos',
    group: 'commercial',
    title: 'Contratos',
    icon: 'doc',
    area: 'contracts',
    path: 'contratos',
    roles: 'Owner, Admin, Recepção e quem tem “Matricular alunos”; encerrar e editar modelos é do Owner e do Admin',
    summary: 'Contratos e termos assinados pelo app, com registro da assinatura, modelos versionados e variáveis preenchidas automaticamente.',
    keywords: ['assinatura eletronica', 'termo', 'documento', 'pdf', 'lgpd', 'uso de imagem'],
    topics: [
      {
        id: 'lista-contratos',
        title: 'Lista de contratos',
        body: 'Indicadores de assinados e vigentes, aguardando assinatura (e parados há mais de 7 dias), renovam em 30 dias e alunos sem contrato. Busca por aluno e chips Todos, Aguardando assinatura, Assinados, Renovam em breve e Encerrados.',
      },
      {
        id: 'enviar-contrato',
        title: 'Enviar contrato para assinatura',
        body: 'Escolha o aluno, a matrícula (ou “Sem matrícula” para termos avulsos) e os documentos. O signatário é o responsável no caso de menor. Aluno sem conta recebe quando entrar no app; menor sem responsável cadastrado bloqueia o envio.',
        steps: ['Clique em “Enviar contrato”', 'Escolha aluno, matrícula e documentos', 'Marque “Exigir assinatura antes do pagamento”, se quiser', 'Clique em “Enviar para assinatura”'],
      },
      {
        id: 'detalhe-contrato',
        title: 'Detalhe e registro da assinatura',
        body: 'Mostra o documento com hash SHA-256, os signatários, “O essencial” que o aluno vê antes do texto e o registro da assinatura (eventos, IP, dispositivo, conta e tempo de leitura). Ações: “Reenviar lembrete”, “Cancelar envio”, “Encerrar contrato” e “Baixar PDF”.',
      },
      {
        id: 'maioridade',
        title: 'Aluno que fez 18 anos',
        body: 'Quando um aluno menor faz 18 anos, o contrato avisa para enviar um novo, desta vez para ele assinar.',
      },
      {
        id: 'modelos',
        title: 'Modelos de contrato',
        body: 'Em “Modelos”, edite o texto (linha com “# ” vira título de seção), defina nome, tipo (Matrícula ou Termo), público (Adulto, Menor ou Qualquer) e se é opcional. O rascunho salva sozinho; “Publicar” cria uma nova versão para os próximos envios. Quem já assinou mantém o texto e o preço da data.',
      },
      {
        id: 'variaveis',
        title: 'Variáveis do modelo',
        body: 'Clique numa variável para inserir {{chave}} no texto: centro, aluno, responsável, matrícula, plano, cobrança, contrato e políticas. Variável desconhecida gera aviso e vira “—” no envio. Use “Pré-visualizar com aluno” para ver o texto preenchido.',
      },
    ],
  },
  {
    id: 'planos',
    group: 'commercial',
    title: 'Planos e pacotes',
    icon: 'badge',
    area: 'plans',
    path: 'planos',
    roles: 'Owner, Admin, Recepção e quem tem “Editar planos e preços” (só quem tem essa permissão edita)',
    summary: 'Mensalidades (aulas por semana, renovam todo mês) e pacotes (créditos com validade).',
    keywords: ['preco', 'mensalidade', 'pacote', 'creditos', 'reajuste', 'valor'],
    topics: [
      {
        id: 'criar-plano',
        title: 'Criar plano ou pacote',
        body: 'Mensal: nome, preço, aulas por semana e reposições por mês. Pacote: nome, preço, créditos e validade em dias. Sem modalidade marcada, vale para todas. Dá para destacar como “Mais vendido”.',
      },
      {
        id: 'como-funcionam',
        title: 'Mensal × pacote',
        body: 'No mensal, a vaga é fixa; falta não justificada conta como aula usada e a justificada gera reposição. No pacote, cada aula consome 1 crédito em qualquer turma elegível com vaga, e créditos vencidos expiram.',
      },
      {
        id: 'alterar-preco',
        title: 'Alterar preço',
        body: 'Informe o novo preço, a partir de quando vale para novas contratações e o motivo. Contratos ativos mantêm o valor contratado. O cartão mostra o preço agendado.',
      },
      {
        id: 'arquivar-plano',
        title: 'Arquivar plano',
        body: '“Arquivar” tira o plano das novas matrículas; “Restaurar” traz de volta.',
      },
    ],
  },
  {
    id: 'financeiro',
    group: 'commercial',
    title: 'Financeiro e cobranças',
    icon: 'wallet',
    area: 'finance',
    path: 'financeiro',
    roles: 'Owner, Admin e quem tem “Ver cobranças e pagamentos”; ações só do Owner e do Admin',
    summary: 'As cobranças do centro aos alunos, mês a mês. Nada é dado como pago só porque a cobrança foi emitida.',
    keywords: ['pix', 'cartao', 'boleto', 'pagamento', 'cobranca', 'fatura', 'asaas', 'estorno', 'baixa', 'receber'],
    topics: [
      {
        id: 'lista-cobrancas',
        title: 'Cobranças do mês',
        body: 'Navegue por mês e filtre por Aprovado, Pendente, Vencido, Contestado, Recusado, Estornado e Cancelado. Indicadores de recebido, aguardando (e há mais de 2h), vencido em aberto e estornos. “Exportar” baixa o CSV.',
      },
      {
        id: 'gerar-pix',
        title: 'Gerar Pix ou cartão',
        body: 'Na cobrança, “Gerar Pix/cartão” cria a fatura no provedor (exige a conta de recebimento conectada). Copie o link ou o “Pix copia e cola” para o aluno, ou use “Reenviar Pix”.',
      },
      {
        id: 'baixa-manual',
        title: 'Confirmar pagamento com comprovante',
        body: '“Confirmar com comprovante” registra pagamento por Pix, cartão, dinheiro, transferência ou outro, com nº do comprovante e motivo, e fica na auditoria. Se houver fatura online, ela é removida e um pagamento online já feito é estornado.',
      },
      {
        id: 'aguardando',
        title: 'Pagamento aguardando confirmação',
        body: 'Pagamentos sem confirmação há mais de 2h aparecem em destaque. “Consultar provedor agora” busca a situação atual no provedor.',
      },
      {
        id: 'cobranca-avulsa',
        title: 'Cobrança avulsa',
        body: 'Para um aluno (o responsável paga, se for menor) ou um pagador livre, com referência, valor e vencimento. Nasce pendente.',
      },
      {
        id: 'cancelar-estornar',
        title: 'Cancelar ou estornar',
        body: '“Cancelar cobrança” não conta como recebida e remove a fatura online, sem mudar a matrícula. “Estornar” devolve até o valor pago, com motivo. “Observação” anota a cobrança.',
      },
    ],
  },
  {
    id: 'assinaturas',
    group: 'commercial',
    title: 'Assinaturas (cobrança recorrente)',
    icon: 'repeat',
    area: 'subscriptions',
    path: 'assinaturas',
    roles: 'Owner, Admin e quem tem “Ver cobranças”; ações só do Owner e do Admin',
    summary: 'A cobrança mensal dos planos. A assinatura nasce sozinha quando uma matrícula mensal fica ativa, e a cobrança de cada mês é gerada 3 dias antes do vencimento.',
    keywords: ['recorrencia', 'mensalidade', 'regua', 'inadimplencia', 'atraso', 'rodada', 'multa', 'juros'],
    topics: [
      {
        id: 'lista-assinaturas',
        title: 'Lista de assinaturas',
        body: 'Receita recorrente, próxima rodada, em atraso e cancelamentos do mês. Filtros Em dia, Em atraso, Pausadas, Cancelando e Encerradas, com busca por pagador ou aluno.',
      },
      {
        id: 'regua',
        title: 'Régua de cobrança',
        body: 'Avisos automáticos ao pagador: D−3 cobrança gerada, D0 vencimento (com multa de 2% e juros de 1% a.m. se a política ligar), D+1 não pago, D+7 lembrete, e conforme a política aviso de bloqueio, check-in com pendência e matrícula suspensa. O detalhe lista os avisos enviados.',
      },
      {
        id: 'acoes-assinatura',
        title: 'Pausar, cobrar agora e cancelar',
        body: '“Pausar” pula os ciclos que vencem na pausa. “Cobrar agora” reenvia a cobrança em aberto mais antiga ou antecipa o próximo ciclo. “Cancelar” é imediato ou no fim do ciclo, conforme a política, e não perdoa cobrança vencida. “Desfazer cancelamento” volta atrás.',
      },
      {
        id: 'mudar-plano',
        title: 'Mudar plano',
        body: '“Agora, com proporcional” cobra a diferença dos dias restantes (bloqueado se houver cobrança em aberto). “No próximo ciclo” muda sem cobrança extra. O cálculo aparece antes de confirmar.',
      },
      {
        id: 'rodada',
        title: 'Rodada de cobrança',
        body: 'Mostra o que a rotina diária das 06:00 fez: cobranças geradas, puladas, lembretes, avisos, bloqueios e suspensões, por assinatura. Sem conta de recebimento, as cobranças nascem sem link e a baixa é feita à mão no Financeiro. Cobrança duplicada é impossível.',
      },
    ],
  },
  {
    id: 'repasses',
    group: 'commercial',
    title: 'Repasses dos professores',
    icon: 'payout',
    area: 'payouts',
    path: 'repasses',
    roles: 'Owner, Admin e quem tem “Ver cobranças”; fechar e pagar é do Owner e do Admin; automação só do Owner',
    summary: 'Cálculo e pagamento do repasse mensal dos professores. Conta aula com chamada finalizada, e quem deu a aula recebe.',
    keywords: ['comissao', 'pagamento professor', 'folha', 'transferencia'],
    topics: [
      {
        id: 'regra-repasse',
        title: 'Regra de repasse',
        body: 'Por professor: por aula dada, % das mensalidades das turmas em que é titular (estorno sai da base), fixo mensal ou sem regra. Aulas sem chamada finalizada ficam fora do repasse por aula.',
      },
      {
        id: 'fechar-pagar',
        title: 'Fechar e pagar',
        body: '“Fechar” congela o valor do mês (“Refazer” recalcula). Depois, “Marcar pago” (data, forma e observação) ou, com conta de recebimento aprovada, “Pagar pelo NexaGO” via Asaas. Depois de pago, o repasse não muda mais.',
        steps: ['Confira aulas e valores por professor (“Detalhe”)', 'Clique em “Fechar” ou “Fechar N repasses”', 'Pague por fora e marque como pago, ou use “Pagar pelo NexaGO”'],
      },
      {
        id: 'automacao',
        title: 'Automação',
        body: '“Fechar o mês sozinho” num dia de 1 a 28 e “Pagar sozinho pelo NexaGO”, com dias para conferir e teto por professor. “Segurar” e “Liberar” controlam o pagamento automático de cada um.',
      },
    ],
  },
  {
    id: 'relatorios',
    group: 'commercial',
    title: 'Relatórios',
    icon: 'chart',
    area: 'reports',
    path: 'relatorios',
    roles: 'Owner, Admin e quem tem “Ver cobranças”',
    summary: 'Desempenho do centro em 30 dias, trimestre ou 6 meses, com exportação em CSV.',
    keywords: ['metricas', 'indicadores', 'inadimplencia', 'ocupacao', 'frequencia', 'csv'],
    topics: [
      {
        id: 'indicadores-relatorio',
        title: 'Indicadores',
        body: 'Aulas previstas (realizadas e canceladas), presença média, reposições e inadimplência (% do cobrado no mês).',
      },
      {
        id: 'cobrado-recebido',
        title: 'Cobrado × recebido e turmas',
        body: 'Gráfico mensal em que só pagamentos aprovados contam, e tabela por turma com ocupação, presença (abaixo de 80% destacada) e receita. “Exportar CSV” baixa os dados.',
      },
    ],
  },
];
