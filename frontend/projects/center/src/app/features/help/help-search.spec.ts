import type { HelpSection } from './help-content';
import { highlightParts, normalizeText, queryTokens, searchHelp } from '@nexago/help-docs';

const sections: HelpSection[] = [
  {
    id: 'turmas',
    group: 'operation',
    title: 'Turmas',
    icon: 'team',
    area: 'classes',
    roles: 'Owner, Admin, Recepção, Professor',
    summary: 'Cadastro das turmas fixas do centro.',
    keywords: ['grade'],
    topics: [
      { id: 'criar', title: 'Criar turma', body: 'Defina dias, horário e capacidade.' },
      { id: 'espera', title: 'Lista de espera', body: 'Quando a turma lota, o aluno entra na fila.', steps: ['Abra a matrícula', 'Libere a vaga'] },
    ],
  },
  {
    id: 'financeiro',
    group: 'commercial',
    title: 'Financeiro',
    icon: 'wallet',
    area: 'finance',
    roles: 'Owner, Admin',
    summary: 'Cobranças avulsas e pagamentos.',
    topics: [
      { id: 'pix', title: 'Cobrança por Pix', body: 'Gere a cobrança e envie o link ao aluno.' },
      { id: 'baixa', title: 'Dar baixa manual', body: 'Registre um pagamento recebido em dinheiro.' },
    ],
  },
];

describe('help-search', () => {
  it('normaliza acento, caixa e espaços', () => {
    expect(normalizeText('  Matrícula   EXPERIMENTAL ')).toBe('matricula experimental');
    expect(queryTokens('Ação  rápida')).toEqual(['acao', 'rapida']);
    expect(queryTokens('   ')).toEqual([]);
  });

  it('busca vazia devolve tudo na ordem original', () => {
    const hits = searchHelp(sections, '  ');
    expect(hits.map((h) => h.section.id)).toEqual(['turmas', 'financeiro']);
    expect(hits[0].topics.length).toBe(2);
  });

  it('acha tópico sem acento e só mostra os tópicos que batem', () => {
    const hits = searchHelp(sections, 'cobranca pix');
    expect(hits.map((h) => h.section.id)).toEqual(['financeiro']);
    expect(hits[0].topics.map((t) => t.id)).toEqual(['pix']);
  });

  it('todas as palavras precisam aparecer, somando título da seção e do tópico', () => {
    expect(searchHelp(sections, 'turma capacidade')[0].topics.map((t) => t.id)).toEqual(['criar']);
    expect(searchHelp(sections, 'turma inexistente')).toEqual([]);
  });

  it('procura também nos passos e nas palavras-chave', () => {
    expect(searchHelp(sections, 'libere vaga')[0].topics.map((t) => t.id)).toEqual(['espera']);
    const byKeyword = searchHelp(sections, 'grade');
    expect(byKeyword.map((h) => h.section.id)).toEqual(['turmas']);
    expect(byKeyword[0].topics.length).toBe(2);
  });

  it('seção cujo título bate mostra todos os tópicos e vem primeiro', () => {
    const hits = searchHelp(sections, 'financeiro');
    expect(hits[0].section.id).toBe('financeiro');
    expect(hits[0].topics.length).toBe(2);
  });

  it('título do tópico pesa mais que o corpo', () => {
    const local: HelpSection[] = [
      { ...sections[0], id: 'a', title: 'A', summary: '', keywords: [], topics: [{ id: 'x', title: 'Outro', body: 'fala de chamada aqui' }] },
      { ...sections[0], id: 'b', title: 'B', summary: '', keywords: [], topics: [{ id: 'y', title: 'Chamada', body: 'registro' }] },
    ];
    expect(searchHelp(local, 'chamada').map((h) => h.section.id)).toEqual(['b', 'a']);
  });

  it('destaca os trechos sem perder os acentos do texto original', () => {
    expect(highlightParts('Matrícula e matricula', 'matricula')).toEqual([
      { text: 'Matrícula', match: true },
      { text: ' e ', match: false },
      { text: 'matricula', match: true },
    ]);
    expect(highlightParts('Sem busca', '')).toEqual([{ text: 'Sem busca', match: false }]);
    expect(highlightParts('Plano mensal', 'men pla')).toEqual([
      { text: 'Pla', match: true },
      { text: 'no ', match: false },
      { text: 'men', match: true },
      { text: 'sal', match: false },
    ]);
  });
});
