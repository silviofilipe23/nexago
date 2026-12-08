import {
  matchesLeadSearch,
  mailtoHref,
  personaLabel,
  siteLeadsErrorMessage,
  toSiteLead,
  whatsappHref,
  type SiteLead,
} from './site-leads';

describe('site-leads', () => {
  const lead = (overrides: Partial<SiteLead> = {}): SiteLead => ({
    id: 'l1',
    name: 'João Araújo',
    email: 'joao@arena.com',
    phone: '(62) 99999-0000',
    org: 'Arena Beira-Mar',
    message: 'Oi',
    persona: 'arena',
    createdAt: null,
    ...overrides,
  });

  describe('toSiteLead', () => {
    it('lê o formato que o site grava', () => {
      const createdAt = new Date(2026, 11, 1);
      const row = toSiteLead(
        'abc',
        {
          name: ' Ana ',
          email: 'Ana@X.com',
          phone: '62 98888-1111',
          org: 'Circuito Sol',
          message: 'Quero um torneio',
          persona: 'organizador',
          source: 'site',
        },
        createdAt,
      );
      expect(row).toEqual({
        id: 'abc',
        name: 'Ana',
        email: 'ana@x.com',
        phone: '62 98888-1111',
        org: 'Circuito Sol',
        message: 'Quero um torneio',
        persona: 'organizador',
        createdAt,
      });
    });

    it('contato geral chega sem organização e sem telefone', () => {
      const row = toSiteLead('g', { name: 'Bia', email: 'b@b.com', phone: '', org: '', message: 'Dúvida', persona: 'geral' }, null);
      expect(row.persona).toBe('geral');
      expect(row.org).toBe('');
      expect(row.phone).toBe('');
    });

    it('campos ausentes ou de tipo errado não quebram a linha', () => {
      const row = toSiteLead('x', { name: 42, persona: 'atleta' }, null);
      expect(row.name).toBe('Sem nome');
      expect(row.email).toBe('');
      expect(row.persona).toBeNull();
    });
  });

  it('rótulo legível para cada persona', () => {
    expect(personaLabel('arena')).toBe('Arena');
    expect(personaLabel('organizador')).toBe('Organizador');
    expect(personaLabel('geral')).toBe('Contato geral');
    expect(personaLabel(null)).toBe('Outro');
  });

  describe('whatsappHref', () => {
    it('celular e fixo com DDD ganham o 55', () => {
      expect(whatsappHref('(62) 99999-0000')).toBe('https://wa.me/5562999990000');
      expect(whatsappHref('62 3333-4444')).toBe('https://wa.me/556233334444');
    });

    it('número que já vem com +55 fica como está', () => {
      expect(whatsappHref('+55 (62) 99999-0000')).toBe('https://wa.me/5562999990000');
    });

    it('sem DDD, com zero na frente ou vazio: sem link', () => {
      expect(whatsappHref('99999-0000')).toBeNull();
      expect(whatsappHref('062999990000')).toBeNull();
      expect(whatsappHref('')).toBeNull();
    });
  });

  it('mailto só para e-mail com @', () => {
    expect(mailtoHref('a@b.com')).toBe('mailto:a@b.com');
    expect(mailtoHref('')).toBeNull();
  });

  describe('matchesLeadSearch', () => {
    it('acha por nome, e-mail e organização, ignorando acento e caixa', () => {
      expect(matchesLeadSearch(lead(), 'joao')).toBeTrue();
      expect(matchesLeadSearch(lead(), 'ARAUJO')).toBeTrue();
      expect(matchesLeadSearch(lead(), '@arena.com')).toBeTrue();
      expect(matchesLeadSearch(lead(), 'beira-mar')).toBeTrue();
    });

    it('não busca na mensagem nem no telefone', () => {
      expect(matchesLeadSearch(lead({ message: 'torneio de verão' }), 'verão')).toBeFalse();
      expect(matchesLeadSearch(lead(), '99999')).toBeFalse();
    });

    it('termo vazio deixa tudo passar', () => {
      expect(matchesLeadSearch(lead(), '   ')).toBeTrue();
    });
  });

  it('mensagens de erro pelo código do Firestore', () => {
    expect(siteLeadsErrorMessage({ code: 'permission-denied' })).toContain('Sem permissão');
    expect(siteLeadsErrorMessage({ code: 'failed-precondition' })).toContain('índice');
    expect(siteLeadsErrorMessage({ code: 'unavailable' })).toContain('Sem resposta');
    expect(siteLeadsErrorMessage(new Error('x'))).toBe('Não foi possível carregar os contatos.');
  });
});
