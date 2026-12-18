import type { HelpSection } from '../help-content';

/** Vendas: clientes (CRM), comandas, estoque, promoções, tipos de cliente, cupons e horários de pico. */
export const VENDAS_SECTIONS: readonly HelpSection[] = [
  {
    id: 'clientes',
    group: 'vendas',
    title: 'Clientes (CRM)',
    icon: 'users',
    area: 'agenda',
    path: '/painel/clientes',
    roles: 'Dono, Gestor e Recepção editam; Manutenção consulta',
    summary: 'Gestão de mensalistas e contratos: cobrança, renovação, inadimplência e conversão de quem joga avulso em mensalista.',
    keywords: ['crm', 'mensalista', 'contrato', 'inadimplente', 'cobranca', 'renovacao', 'whatsapp'],
    topics: [
      {
        id: 'hoje',
        title: 'Aba Hoje: a fila do time',
        body: 'Receita recorrente, dinheiro em risco, renovação em 90 dias e quem está pronto para plano. A fila separa quem vence esta semana, não renovou, está inadimplente ou sumiu, com WhatsApp (mensagem pronta, registra o contato), cobrar online, registrar pagamento e renovar.',
      },
      {
        id: 'lembretes',
        title: 'Lembretes automáticos',
        body: 'Push às 9h, só para quem tem conta: mensalidade vencendo (3 dias antes e no dia), atrasada (+1 e +7 dias), contrato terminando (15 e 3 dias antes), “Sentimos sua falta” (14 dias sem jogar) e o resumo do dia para o time.',
      },
      {
        id: 'base-clientes',
        title: 'Aba Clientes',
        body: 'Filtre mensalistas ativos, vencendo, que não renovaram, inadimplentes, cancelados e avulsos, por dia de vencimento ou por nome e telefone. Dá para exportar CSV.',
      },
      {
        id: 'conversao',
        title: 'Aba Conversão',
        body: 'Funil de quem jogou avulso até virar mensalista. “Prontos” são quem fez 6+ reservas em 90 dias em 4+ semanas. Escolha um modelo de mensagem, abra no WhatsApp e, se fechar, “Criar contrato”.',
      },
      {
        id: 'contrato',
        title: 'Criar contrato',
        body: '“Novo contrato”: cliente (da base, seguidor ou sem app), plano, valor mensal, período (mensal a anual), vencimento (05, 15 ou 25), horas por semana, início, observação e “Renovar sozinho”. O resumo mostra as parcelas.',
      },
      {
        id: 'cobrar',
        title: 'Cobrar e registrar pagamento',
        body: '“Cobrar online” gera um link (Asaas, com CPF) para as parcelas escolhidas, pronto para o WhatsApp. “Registrar pagamento” dá baixa manual por Pix, dinheiro, maquininha ou transferência.',
      },
      {
        id: 'ficha',
        title: 'Ficha do cliente',
        body: 'Contrato, uso da semana, parcelas, jogos por mês e linha do tempo. “Registrar contato” guarda o resultado (sem resposta, prometeu pagar, fechou…) e o canal.',
      },
    ],
  },
  {
    id: 'comandas',
    group: 'vendas',
    title: 'Comandas',
    icon: 'bookmark',
    area: 'comandas',
    path: '/painel/comandas',
    roles: 'Dono, Gestor e Recepção editam; Financeiro consulta',
    summary: 'Consumo do balcão e do app: lance produtos, receba pagamentos e feche a comanda.',
    keywords: ['bar', 'consumo', 'balcao', 'conta', 'pedido', 'caixa'],
    topics: [
      {
        id: 'abrir-comanda',
        title: 'Abrir comanda',
        body: '“Nova comanda” pede o nome do cliente e não fica vinculada a reserva. A lista mostra abertas, faturado hoje e ticket médio, com os status Aberta, Em fechamento, Parcialmente paga e Fechada.',
      },
      {
        id: 'lancar',
        title: 'Lançar e remover itens',
        body: 'Busque o produto ou use as categorias: um toque lança 1 unidade. Produto sem saldo aparece como “Sem estoque”. “Remover” devolve o item ao estoque, se a comanda estiver aberta. Cada item mostra se veio do app ou do balcão.',
      },
      {
        id: 'pagar-comanda',
        title: 'Receber e fechar',
        body: '“Registrar pagamento” aceita Pix, crédito, débito, dinheiro, carteira ou outro. O resumo mostra consumo, locação, total, pago e restante. Comanda sem consumo pode ser fechada direto.',
      },
    ],
  },
  {
    id: 'estoque',
    group: 'vendas',
    title: 'Estoque',
    icon: 'box',
    area: 'estoque',
    path: '/painel/estoque',
    roles: 'Dono, Gestor e Manutenção editam; Recepção consulta',
    summary: 'Produtos vendidos na comanda e no cardápio do app, com custo, preço, margem e movimentações de estoque.',
    keywords: ['produto', 'bebida', 'cardapio', 'inventario', 'margem'],
    topics: [
      {
        id: 'novo-produto',
        title: 'Cadastrar produto',
        body: 'Nome, emoji ou foto (JPG, PNG ou WebP até 25 MB; aparece na comanda e no cardápio), categoria, preço de custo, preço de venda, quantidade inicial e estoque mínimo.',
      },
      {
        id: 'ajustar-estoque',
        title: 'Ajustar estoque',
        body: '“Ajustar estoque” registra compra, ajuste (+ ou −) ou perda, com quantidade e motivo. O detalhe do produto mostra todas as movimentações, incluindo as vendas.',
      },
      {
        id: 'niveis',
        title: 'Estoque baixo e esgotado',
        body: 'Os indicadores mostram produtos com estoque baixo (abaixo do mínimo), esgotados e o valor em estoque. Produto que sai de linha pode ser desativado ou excluído definitivamente.',
      },
    ],
  },
  {
    id: 'promocoes',
    group: 'vendas',
    title: 'Promoções',
    icon: 'tag',
    area: 'promocoes',
    path: '/painel/promocoes',
    roles: 'Dono, Gestor e Financeiro',
    summary: 'Desconto automático por dia e horário, sem precisar de cupom.',
    keywords: ['desconto', 'happy hour', 'oferta'],
    topics: [
      {
        id: 'nova-promocao',
        title: 'Criar promoção',
        body: 'Nome, quadras (todas ou específicas), dias (nenhum marcado = todos), horário, vigência opcional e desconto em % ou em R$ por hora. O desconto aparece sozinho para o atleta.',
      },
      {
        id: 'status-promocao',
        title: 'Status',
        body: 'Filtre Ativas, Agendadas, Expiradas e Pausadas. Promoção não acumula com cupom: vale o maior desconto.',
      },
    ],
  },
  {
    id: 'tipos-cliente',
    group: 'vendas',
    title: 'Tipos de cliente (preço por perfil)',
    icon: 'tag',
    area: 'promocoes',
    path: '/painel/preco-por-perfil',
    roles: 'Dono, Gestor e Financeiro; banco de horas exige editar a agenda',
    summary: 'Preço próprio para alunos, professores e outros perfis, e o banco de horas do mensalista.',
    keywords: ['preco por perfil', 'aluno', 'professor', 'banco de horas', 'avulso'],
    topics: [
      {
        id: 'perfis',
        title: 'Perfis com preço próprio',
        body: 'Crie perfis (ex.: Aluno, Professor) com preço fixo por hora ou % de desconto. O perfil Aluno pode reconhecer sozinho quem tem matrícula ativa numa turma. Não acumula: vale o menor preço entre perfil, promoção e cupom.',
      },
      {
        id: 'validados',
        title: 'Atletas validados',
        body: 'Adicione atletas a um perfil pela busca, troque o perfil ou remova.',
      },
      {
        id: 'banco-horas',
        title: 'Banco de horas do mensalista',
        body: 'Com a opção ligada, as reservas do mensalista descontam do banco de horas do contrato. Mensalidade atrasada faz a reserva ser paga até quitar.',
      },
    ],
  },
  {
    id: 'cupons',
    group: 'vendas',
    title: 'Cupons',
    icon: 'tag',
    area: 'promocoes',
    path: '/painel/cupons',
    roles: 'Dono, Gestor e Financeiro',
    summary: 'Códigos de desconto para o atleta digitar na reserva, ou mostrados no app.',
    keywords: ['codigo', 'voucher', 'desconto'],
    topics: [
      {
        id: 'novo-cupom',
        title: 'Criar cupom',
        body: 'Código (mínimo 3 caracteres, em maiúsculas, não muda depois), desconto em % ou R$, vigência opcional, limite total e por atleta, e divulgação: “Só quem tem o código” ou “Mostrar no app”.',
      },
      {
        id: 'desativar-cupom',
        title: 'Acompanhar e desativar',
        body: 'Veja cupons ativos e resgates. A lista mostra usos e status (Ativo, Agendado, Expirado, Desativado). Cupom e promoção automática não acumulam: vale o maior desconto.',
      },
    ],
  },
  {
    id: 'horarios-pico',
    group: 'vendas',
    title: 'Horários de pico',
    icon: 'tag',
    area: 'promocoes',
    path: '/painel/horarios-pico',
    roles: 'Dono, Gestor e Financeiro',
    summary: 'Reserva mínima de 2 ou 3 horas nos horários mais disputados, com liberação automática perto do horário.',
    keywords: ['pico', 'horario nobre', 'minimo', 'duracao minima'],
    topics: [
      {
        id: 'nova-regra',
        title: 'Criar regra',
        body: 'Nome, início e fim, dias (nenhum = todos), quadras (nenhuma = todas) e reserva mínima de 2 ou 3 horas.',
      },
      {
        id: 'liberacao',
        title: 'Liberar perto do horário',
        body: '“Liberar automaticamente perto do horário” derruba a exigência de 1 a 48h antes, para não sobrar horário vazio. Pause ou ative a regra pela lista.',
      },
    ],
  },
];
