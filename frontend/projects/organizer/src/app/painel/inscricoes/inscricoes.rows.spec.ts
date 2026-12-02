import type { AthleteContact, TwinRegistrationPair } from '../data/athlete-contacts-repository';
import { EMPTY_INSCRIPTION_UNIFORM, type TournamentInscription } from '../data/inscriptions-repository';
import { EMPTY_TOURNAMENT_COLLECTED } from '../data/tournament-collected';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { TWIN_NOTE, TWIN_NOTE_SAME_TEAM, buildInscricaoRows } from './inscricoes.rows';

function participant(uid: string, name: string) {
  return { uid, name, photoUrl: null, levelsBySport: {}, legacyLevel: null };
}

function contact(uid: string, over: Partial<AthleteContact> = {}): [string, AthleteContact] {
  return [uid, { uid, fullName: '', nickname: '', phoneNumber: '', email: '', ...over }];
}

function inscription(over: Partial<TournamentInscription> = {}): TournamentInscription {
  return {
    id: 'i1',
    tournamentId: 't1',
    categoryId: 'femB',
    teamId: 'team-1',
    teamName: 'Ana / Bia',
    customTeamName: null,
    participants: [participant('u1', 'Ana'), participant('u2', 'Bia')],
    participantNames: ['Ana', 'Bia'],
    paymentStatus: 'pending',
    paid: false,
    paidByOrganizer: false,
    needsVerification: false,
    sharePaidCount: 0,
    sharePaidUids: [],
    organizerConfirmedShareUids: [],
    partnerPending: false,
    lgpdAcceptedUids: [],
    uniformPlayer1: EMPTY_INSCRIPTION_UNIFORM,
    uniformPlayer2: EMPTY_INSCRIPTION_UNIFORM,
    uniformByUid: {},
    teamSize: null,
    captainUid: null,
    viaQualify: false,
    paidAmount: 0,
    onWaitlist: false,
    cancellationRequest: null,
    createdAt: null,
    ...over,
  };
}

function category(over: Partial<OrganizerTournamentCategory> = {}): OrganizerTournamentCategory {
  return {
    id: 'femB',
    name: 'Feminino B',
    gender: 'female',
    maxTeams: null,
    entryFee: 0,
    teamSize: null,
    bracketFormat: null,
    teamsPerGroup: 3,
    qualifiersPerGroup: 2,
    kocTeamsPerCourt: 4,
    kocRoundsPerBracket: 1,
    kocQualifiersPerRound: 2,
    kocPhases: null,
    kocMaxTeamsPerRound: 5,
    kocRoundDurationSec: 900,
    bestOf: null,
    uniformType: null,
    uniformNumberOnShirt: false,
    uniformNameOnShirt: false,
    uniformSizeOptionsTop: [],
    uniformSizeOptionsShorts: [],
    ...over,
  };
}

function tournament(over: Partial<OrganizerTournament> = {}): OrganizerTournament {
  return {
    id: 't1',
    name: 'Circuito Verão 2026',
    managerId: 'u1',
    sportLabel: 'Beach Tennis',
    sportId: 'beachTennis',
    coverUrl: null,
    status: 'andamento',
    visibility: 'publicListing',
    paymentMode: 'appPixCard',
    collected: EMPTY_TOURNAMENT_COLLECTED,
    startAt: null,
    endAt: null,
    city: null,
    location: null,
    qualifyLinks: [],
    categories: [category()],
    capacity: null,
    waitlistEnabled: true,
    leagueId: null,
    courts: [],
    courtsCount: 0,
    matchOps: {
      dayStart: '08:00',
      dayEnd: '22:00',
      defaultMatchDurationMin: 30,
      minRestBetweenMatchesMin: 30,
      dynamicRescheduleEnabled: false,
    },
    bigScreen: null,
    uniformRequired: false,
    uniformNumberOnShirt: false,
    uniformNameOnShirt: false,
    sponsors: [],
    myRole: null,
    ...over,
  };
}

describe('buildInscricaoRows', () => {
  it('põe a inscrição mais recente no topo', () => {
    const rows = buildInscricaoRows(
      [
        inscription({ id: 'velha', createdAt: new Date('2026-08-01T10:00:00Z') }),
        inscription({ id: 'nova', createdAt: new Date('2026-08-20T10:00:00Z') }),
      ],
      tournament(),
      new Map(),
    );
    expect(rows.map((r) => r.id)).toEqual(['nova', 'velha']);
  });

  it('casa o telefone com o atleta pelo uid', () => {
    const rows = buildInscricaoRows(
      [inscription()],
      tournament(),
      new Map([contact('u2', { phoneNumber: '11988887777' })]),
    );
    expect(rows[0]?.athletes.map((a) => a.phone)).toEqual(['', '11988887777']);
  });

  // O organizador identifica o atleta pelo cadastro, não pelo apelido do perfil público: dois
  // "Bia" no mesmo torneio só se separam pelo nome completo e pelo e-mail.
  it('casa nome completo, apelido e e-mail com o atleta pelo uid', () => {
    const rows = buildInscricaoRows(
      [inscription()],
      tournament(),
      new Map([
        contact('u1', { fullName: 'Ana Clara Souza', nickname: 'Ana', email: 'ana@exemplo.com' }),
        contact('u2', { fullName: 'Beatriz Lima', nickname: 'Bia', email: 'bia@exemplo.com' }),
      ]),
    );
    expect(rows[0]?.athletes.map((a) => [a.fullName, a.nickname, a.email])).toEqual([
      ['Ana Clara Souza', 'Ana', 'ana@exemplo.com'],
      ['Beatriz Lima', 'Bia', 'bia@exemplo.com'],
    ]);
  });

  it('sem contato, o nome completo cai no nome do perfil e o e-mail fica vazio', () => {
    const atleta = buildInscricaoRows([inscription()], tournament(), new Map())[0]?.athletes[0];
    expect([atleta?.fullName, atleta?.nickname, atleta?.email]).toEqual(['Ana', '', '']);
  });

  // Cadastro sem nome completo cai no nome do perfil, que É o apelido: mostrar os dois seria
  // "Bia “Bia”".
  it('esconde o apelido quando ele repete o nome completo', () => {
    const atleta = buildInscricaoRows(
      [inscription()],
      tournament(),
      new Map([contact('u2', { nickname: 'bia' })]),
    )[0]?.athletes[1];
    expect([atleta?.fullName, atleta?.nickname]).toEqual(['Bia', '']);
  });

  it('a busca acha o atleta pelo nome completo, pelo apelido e pelo e-mail', () => {
    const search = buildInscricaoRows(
      [inscription()],
      tournament(),
      new Map([contact('u2', { fullName: 'Beatriz Gonçalves', nickname: 'Bizinha', email: 'Bia.G@exemplo.com' })]),
    )[0]?.search;
    expect(search).toContain('beatriz goncalves');
    expect(search).toContain('bizinha');
    expect(search).toContain('bia.g@exemplo.com');
  });

  it('linha sem elenco resolvido não inventa nome completo nem e-mail', () => {
    const atleta = buildInscricaoRows([inscription({ participants: [] })], tournament(), new Map())[0]?.athletes[0];
    expect([atleta?.uid, atleta?.name, atleta?.fullName, atleta?.email]).toEqual(['', 'Ana / Bia', '', '']);
  });

  // Na lista viva os contatos chegam DEPOIS das inscrições (callable à parte): a linha tem de
  // existir sem telefone e ganhar o número quando ele chega, sem recarregar nada.
  it('monta a linha sem telefone nenhum enquanto os contatos não chegaram', () => {
    const rows = buildInscricaoRows([inscription()], tournament(), new Map());
    expect(rows[0]?.athletes.map((a) => a.phone)).toEqual(['', '']);
  });

  // Mesmo motivo: o doc do torneio é outra ida à rede e pode chegar depois da primeira emissão
  // do listener — sem ele a linha aparece com a categoria em branco, não some.
  it('resolve o nome da categoria pelo torneio, e usa “—” sem torneio carregado', () => {
    expect(buildInscricaoRows([inscription()], tournament(), new Map())[0]?.categoria).toBe('Feminino B');
    expect(buildInscricaoRows([inscription()], null, new Map())[0]?.categoria).toBe('—');
  });

  it('diz “declararam” no modo direto e “pagaram” no modo app', () => {
    const parcial = inscription({ teamSize: 4, sharePaidCount: 1 });
    expect(buildInscricaoRows([parcial], tournament(), new Map())[0]?.payNote).toBe('1 de 4 pagaram');
    expect(
      buildInscricaoRows([parcial], tournament({ paymentMode: 'directWithOrganizer' }), new Map())[0]?.payNote,
    ).toBe('1 de 4 declararam');
  });

  // Pix/cartão pelo app passa pelo webhook: o dinheiro já está na conta, não há o que conferir.
  // Só no modo direto a parte do atleta é uma declaração ("Já paguei") esperando o organizador.
  describe('parte do atleta paga pelo app', () => {
    const parcial = inscription({ sharePaidUids: ['u2'], sharePaidCount: 1 });

    it('no modo app, quem quitou a parte conta como pago pelo app', () => {
      const athletes = buildInscricaoRows([parcial], tournament(), new Map())[0]?.athletes;
      expect(athletes?.map((a) => a.sharePaidOnline)).toEqual([false, true]);
    });

    it('no modo direto, a parte quitada é declaração, não pagamento pelo app', () => {
      const athletes = buildInscricaoRows(
        [parcial],
        tournament({ paymentMode: 'directWithOrganizer' }),
        new Map(),
      )[0]?.athletes;
      expect(athletes?.map((a) => a.sharePaidOnline)).toEqual([false, false]);
    });

    it('a baixa manual do organizador não vira pagamento pelo app', () => {
      const athletes = buildInscricaoRows(
        [inscription({ sharePaidUids: ['u2'], organizerConfirmedShareUids: ['u2'], sharePaidCount: 1 })],
        tournament(),
        new Map(),
      )[0]?.athletes;
      expect(athletes?.[1]?.sharePaidOnline).toBe(false);
    });

    it('sem o torneio carregado não afirma que o dinheiro entrou', () => {
      const athletes = buildInscricaoRows([parcial], null, new Map())[0]?.athletes;
      expect(athletes?.[1]?.sharePaidOnline).toBe(false);
    });
  });

  it('mostra a hora da inscrição, junto da data por extenso na gaveta', () => {
    const row = buildInscricaoRows(
      [inscription({ createdAt: new Date('2026-08-12T14:32:00-03:00') })],
      tournament(),
      new Map(),
    )[0];
    expect(row?.time).toBe('14:32');
    expect(row?.dateLong).toBe('12 de agosto de 2026 às 14:32');
  });

  it('hora e data por extenso caem no fallback sem `createdAt`', () => {
    const row = buildInscricaoRows([inscription()], tournament(), new Map())[0];
    expect(row?.time).toBe('—');
    expect(row?.dateLong).toBe('Data não registrada');
  });

  /** "Possível duplicado": o servidor manda os pares (mesma pessoa, duas contas, mesma
   *  categoria) e a linha só mostra o selo enquanto o par ainda vale na lista ao vivo. */
  describe('possível duplicado', () => {
    const joanaDuasVezes = (): TournamentInscription[] => [
      inscription({ id: 'r1', teamName: 'Joana / Bia', participants: [participant('jg', 'Joana'), participant('bia', 'Bia')] }),
      inscription({ id: 'r2', teamName: 'Jô / Carla', participants: [participant('je', 'Jô'), participant('carla', 'Carla')] }),
      inscription({ id: 'r3', teamName: 'Ana / Duda', participants: [participant('ana', 'Ana'), participant('duda', 'Duda')] }),
    ];
    const pair: TwinRegistrationPair = { categoryId: 'femB', registrationIds: ['r1', 'r2'], uids: ['jg', 'je'] };
    const byId = (rows: ReturnType<typeof buildInscricaoRows>) => new Map(rows.map((r) => [r.id, r]));

    it('marca as duas inscrições do par, e só elas', () => {
      const rows = byId(buildInscricaoRows(joanaDuasVezes(), tournament(), new Map(), [pair]));
      expect(rows.get('r1')?.twinNote).toBe(`${TWIN_NOTE} (Jô / Carla)`);
      expect(rows.get('r2')?.twinNote).toBe(`${TWIN_NOTE} (Joana / Bia)`);
      expect(rows.get('r3')?.twinNote).toBeNull();
    });

    it('a nota vai no atleta do par, não no parceiro', () => {
      const r1 = byId(buildInscricaoRows(joanaDuasVezes(), tournament(), new Map(), [pair])).get('r1');
      expect(r1?.athletes.map((a) => a.twinNote)).toEqual([`${TWIN_NOTE} (Jô / Carla)`, '']);
    });

    it('sem par, nenhuma linha ganha selo', () => {
      const rows = buildInscricaoRows(joanaDuasVezes(), tournament(), new Map());
      expect(rows.every((r) => r.twinNote === null && r.athletes.every((a) => a.twinNote === ''))).toBeTrue();
    });

    it('elenco com as duas contas da mesma pessoa avisa na própria inscrição', () => {
      const rows = buildInscricaoRows(
        [inscription({ id: 'r1', participants: [participant('jg', 'Joana'), participant('je', 'Jô')] })],
        tournament(),
        new Map(),
        [{ categoryId: 'femB', registrationIds: ['r1', 'r1'], uids: ['jg', 'je'] }],
      );
      expect(rows[0]?.twinNote).toBe(TWIN_NOTE_SAME_TEAM);
      expect(rows[0]?.athletes.map((a) => a.twinNote)).toEqual([
        'Mesmo WhatsApp de Jô, desta inscrição',
        'Mesmo WhatsApp de Joana, desta inscrição',
      ]);
    });

    // O par é a foto do instante da busca de contatos, que só se repete quando entra atleta novo.
    it('derruba o selo quando a outra inscrição sai da lista', () => {
      const semR2 = joanaDuasVezes().filter((i) => i.id !== 'r2');
      const r1 = buildInscricaoRows(semR2, tournament(), new Map(), [pair]).find((r) => r.id === 'r1');
      expect(r1?.twinNote).toBeNull();
    });

    it('derruba o selo quando a conta foi substituída na inscrição', () => {
      const trocada = joanaDuasVezes().map((i) =>
        i.id === 'r2' ? { ...i, participants: [participant('nova', 'Nova'), participant('carla', 'Carla')] } : i,
      );
      const rows = byId(buildInscricaoRows(trocada, tournament(), new Map(), [pair]));
      expect(rows.get('r1')?.twinNote).toBeNull();
      expect(rows.get('r2')?.twinNote).toBeNull();
    });

    it('derruba o selo quando uma das duplas mudou de categoria', () => {
      const movida = joanaDuasVezes().map((i) => (i.id === 'r2' ? { ...i, categoryId: 'mascA' } : i));
      const r1 = buildInscricaoRows(movida, tournament(), new Map(), [pair]).find((r) => r.id === 'r1');
      expect(r1?.twinNote).toBeNull();
    });
  });
});
