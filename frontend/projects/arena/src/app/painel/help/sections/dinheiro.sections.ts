import type { HelpSection } from '../help-content';

/** Dinheiro: financeiro (saldo, saque, notas, fiscal) e ocupação. */
export const DINHEIRO_SECTIONS: readonly HelpSection[] = [
  {
    id: 'financeiro',
    group: 'dinheiro',
    title: 'Financeiro',
    icon: 'cash',
    area: 'financeiro',
    path: '/painel/financeiro',
    roles: 'Dono; Gestor e Financeiro consultam. Só o dono saca',
    summary: 'Saldo, valores a liberar, recebimentos, saques, relatórios, notas fiscais e créditos de clima.',
    keywords: ['saldo', 'saque', 'pix', 'repasse', 'extrato', 'dinheiro', 'nota fiscal'],
    topics: [
      {
        id: 'saldo',
        title: 'Saldo e a liberar',
        body: 'Saldo disponível, recebido, sacado e próximo repasse, em 7, 30 ou 90 dias. Pagamento no cartão fica “A liberar” e cai cerca de 32 dias depois. As movimentações filtram recebimentos e saques.',
      },
      {
        id: 'saque',
        title: 'Solicitar saque',
        body: 'Só o dono. Mínimo de R$ 20, com “Sacar tudo”, para a chave Pix cadastrada (CPF, CNPJ, e-mail, celular ou aleatória). Saque acima de R$ 500 passa por aprovação manual e só pode haver um pendente por vez. Tarifa de R$ 1,75 por saque.',
        steps: ['Abra Financeiro', 'Cadastre a chave Pix, se ainda não tiver', 'Clique em “Solicitar saque” e informe o valor', 'Confirme'],
      },
      {
        id: 'notas',
        title: 'Notas fiscais',
        body: 'Lista as notas por período e status (Na fila, Processando, Autorizada, Rejeitada, Cancelada), com PDF e XML. O dono escolhe emitir sempre, só quando o cliente pedir ou desligado, e pode “Reemitir” notas rejeitadas.',
      },
      {
        id: 'config-fiscal',
        title: 'Configurar a emissão de notas',
        body: 'Só o dono, em cinco passos: dados da empresa (CNPJ, regime, endereço, código IBGE), catálogo de serviços (código municipal e ISS), termo de autorização, certificado A1 com senha (a senha não é guardada) e nota de teste.',
      },
    ],
  },
  {
    id: 'ocupacao',
    group: 'dinheiro',
    title: 'Ocupação',
    icon: 'chart-bar',
    area: 'financeiro',
    path: '/painel/relatorios/ocupacao',
    roles: 'Dono, Gestor e Financeiro',
    summary: 'Relatório de uso das quadras: reservas, horas, atletas únicos, no-show e recorrência por período.',
    keywords: ['relatorio', 'uso', 'taxa de ocupacao', 'no-show'],
    topics: [
      {
        id: 'periodo',
        title: 'Escolher o período',
        body: 'Atalhos de 7, 30 ou 90 dias ou um intervalo De/Até com “Aplicar”.',
      },
      {
        id: 'indicadores-ocupacao',
        title: 'Indicadores',
        body: 'Total de reservas, horas reservadas, atletas únicos, taxa de no-show e recorrência, e a tabela de ocupação por quadra com o % do total.',
      },
    ],
  },
];
