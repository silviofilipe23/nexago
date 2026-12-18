import type { HelpSection } from '../help-content';

/** Aulas: a escola da arena (turmas, alunos, planos, chamada, professores e repasse). */
export const AULAS_SECTION: HelpSection = {
  id: 'aulas',
  group: 'operacao',
  title: 'Aulas',
  icon: 'school',
  area: 'agenda',
  path: '/painel/aulas',
  roles: 'Dono, Gestor e Recepção editam; Manutenção consulta; repasse só com acesso ao financeiro',
  summary: 'A escola da arena: turmas, alunos, matrículas, planos, cobrança, chamada, contratos, professores, repasse, mensagens e avaliações das aulas.',
  keywords: ['escola', 'turma', 'aluno', 'professor', 'matricula', 'chamada', 'experimental'],
  topics: [
    {
      id: 'visao-geral',
      title: 'Visão geral',
      body: 'Aulas hoje, alunos nas turmas, ocupação, receita do mês e em atraso, com as listas “Aulas de hoje”, “Precisa de atenção” e “Ocupação por professor”. Atalhos “Aula avulsa” e “Criar turma”.',
    },
    {
      id: 'agendar-aula',
      title: 'Agendar aula avulsa',
      body: 'Escolha o tipo (Turma, Particular, Dupla ou Experimental), alunos (NexaGO ou sem conta), professor, quadra, data, início e duração. O formulário avisa conflito de quadra.',
    },
    {
      id: 'turmas',
      title: 'Criar e gerenciar turmas',
      body: 'Nome, formato, modalidade, nível, professor (precisa de conta NexaGO), dias, horário, duração, período, quadra (com prévia de conflitos em 35 dias) e vagas (1 a 40). Na turma: matricular, adicionar sem plano, lista de espera (“Oferecer vaga” pelo WhatsApp), pausar e encerrar.',
    },
    {
      id: 'cancelar-aula',
      title: 'Cancelar aula',
      body: 'Escolha o motivo (Chuva, Professor ausente, Manutenção, Feriado, Outro), escreva um recado e marque “Gerar crédito de reposição”, se for o caso. A quadra volta para o aluguel.',
    },
    {
      id: 'chamada-aula',
      title: 'Fazer chamada',
      body: 'A chamada abre no dia da aula. Marque Presente, Falta ou Justificada (ou “Marcar restantes presentes”), encaixe reposição (usa crédito) ou experimental (sem cobrança) e use “Fechar chamada”. Depois de fechada, “Salvar correções” ajusta.',
    },
    {
      id: 'matricula-aula',
      title: 'Nova matrícula',
      body: 'Quatro passos: aluno, plano (mensalidade ou pacote), horários (turma lotada leva à lista de espera) e pagamento (ciclo, online pelo Asaas com CPF ou manual, vencimento e isenção da taxa de matrícula). No fim, copie o link ou cobre pelo WhatsApp.',
    },
    {
      id: 'alunos-aula',
      title: 'Alunos e mensalidades',
      body: 'Filtre Em atraso, Vencendo, Com créditos, Pausados e Encerrados. Na ficha: mensagem e WhatsApp, pausar (férias) ou cancelar o plano, créditos de reposição, frequência de 8 semanas e mensalidades (copiar link, cobrar, registrar pagamento, cancelar, desfazer).',
    },
    {
      id: 'cancelamentos-aula',
      title: 'Cancelamentos e multas',
      body: 'Quem está saindo, multas em aberto e pagas e o motivo nº 1. No detalhe: “Desfazer cancelamento”, “Encerrar agora (libera a vaga hoje)” e “Isentar multa” com motivo.',
    },
    {
      id: 'planos-aula',
      title: 'Planos de aula',
      body: 'Mensalidade (1 a 7 aulas por semana, reposições por mês), pacote (créditos e validade) ou avulsa; o tipo não muda depois de criado. Defina professores, ciclos, formas de pagamento, vencimento, aviso prévio e multa de cancelamento, e se pode ser contratado pelo app.',
    },
    {
      id: 'contratos-aula',
      title: 'Contratos',
      body: 'Contratos assinados de alunos e professores, modelos com variáveis (“Publicar versão N”) e envio a professor. No detalhe, “Cancelar envio” ou “Encerrar contrato”.',
    },
    {
      id: 'professores-aula',
      title: 'Professores e repasse',
      body: 'Adicione professores (com conta NexaGO), modalidade, telefone e cor, e o modelo de repasse: % da receita, valor por aula ou por aluno presente. No Repasse do mês: fechar mês (com ajuste e motivo), recalcular, registrar pagamento ou “Pagar pelo nexaGO” (só o dono; não dá para desfazer).',
    },
    {
      id: 'mensagens-aula',
      title: 'Mensagens',
      body: 'Conversas com os alunos (Enter envia, Shift+Enter quebra linha). A conversa é encerrada quando o aluno sai.',
    },
    {
      id: 'avaliacoes-aula',
      title: 'Avaliações das aulas',
      body: 'Médias de aula, professor e local (a partir de 3 avaliações) e chamados abertos. Filtre e use “Responder” ou “Responder e resolver”.',
    },
    {
      id: 'regras-aula',
      title: 'Regras e vitrine',
      body: 'Regras: validade do crédito, falta justificada gera crédito (com antecedência mínima), cobrança pelo Asaas, vencimento padrão, taxa de matrícula e lembrete 2h antes da aula. Vitrine no app: capa, descrição e aula experimental (valor 0 = grátis).',
    },
  ],
};
