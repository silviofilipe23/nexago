import {
  formatHHMM,
  gridEndMin,
  gridPlacement,
  visualDurations,
  matchBelongsToDay,
  minutesFromDayStart,
  parseHHMM,
  previewBlocksByCourt,
  spDayKey,
  spWallToDate,
  startTimeOptions,
  tournamentDayKeys,
  tournamentDayKeysFromMatches,
  wallClockLabel,
} from './auto-schedule-preview';

const DAY = '2026-10-24';

describe('parseHHMM / formatHHMM', () => {
  it('converte ida e volta', () => {
    expect(parseHHMM('07:00')).toBe(420);
    expect(parseHHMM('24:00')).toBe(1440);
    expect(formatHHMM(420)).toBe('07:00');
    expect(formatHHMM(1470)).toBe('24:30');
  });
});

describe('minutesFromDayStart', () => {
  it('conta a partir da meia-noite na parede SP', () => {
    expect(minutesFromDayStart(spWallToDate(DAY, 480), DAY)).toBe(480);
  });

  it('não reinicia na virada do dia', () => {
    // 00:30 do dia seguinte = 1470 min do dia selecionado, não 30.
    const pastMidnight = new Date(`${DAY}T00:30:00-03:00`);
    pastMidnight.setDate(pastMidnight.getDate() + 1);
    expect(minutesFromDayStart(pastMidnight, DAY)).toBe(1470);
  });
});

describe('startTimeOptions', () => {
  it('vai da abertura até o último slot que cabe', () => {
    expect(startTimeOptions(420, 540, 30)).toEqual([420, 450, 480, 510]);
  });

  it('devolve ao menos a abertura em janela degenerada', () => {
    expect(startTimeOptions(420, 420, 30)).toEqual([420]);
    expect(startTimeOptions(420, 300, 30)).toEqual([420]);
  });
});

describe('previewBlocksByCourt', () => {
  const slot = (matchId: string, courtId: string, startMin: number, durMin = 30) => ({
    matchId,
    courtId,
    start: spWallToDate(DAY, startMin).toISOString(),
    end: spWallToDate(DAY, startMin + durMin).toISOString(),
  });

  it('agrupa por quadra e ordena por horário', () => {
    const blocks = previewBlocksByCourt(
      [slot('m2', 'Q1', 510), slot('m1', 'Q1', 480), slot('m3', 'Q2', 480)],
      { dayKey: DAY, fallbackDurMin: 30 },
    );

    expect(blocks['Q1'].map((b) => b.matchId)).toEqual(['m1', 'm2']);
    expect(blocks['Q1'][0]).toEqual({ matchId: 'm1', courtId: 'Q1', startMin: 480, durMin: 30 });
    expect(blocks['Q2'].map((b) => b.matchId)).toEqual(['m3']);
  });

  it('deriva a duração do próprio slot', () => {
    const blocks = previewBlocksByCourt([slot('m1', 'Q1', 480, 50)], { dayKey: DAY, fallbackDurMin: 30 });
    expect(blocks['Q1'][0].durMin).toBe(50);
  });

  it('cai na duração padrão quando o fim é inválido', () => {
    const blocks = previewBlocksByCourt(
      [{ matchId: 'm1', courtId: 'Q1', start: spWallToDate(DAY, 480).toISOString(), end: '' }],
      { dayKey: DAY, fallbackDurMin: 45 },
    );
    expect(blocks['Q1'][0].durMin).toBe(45);
  });

  it('descarta slot sem quadra ou com início inválido', () => {
    const blocks = previewBlocksByCourt(
      [
        { matchId: 'm1', courtId: '  ', start: spWallToDate(DAY, 480).toISOString(), end: '' },
        { matchId: 'm2', courtId: 'Q1', start: 'nao-e-data', end: '' },
      ],
      { dayKey: DAY, fallbackDurMin: 30 },
    );
    expect(blocks).toEqual({});
  });

  it('mantém depois da meia-noite o que transborda a jornada', () => {
    const blocks = previewBlocksByCourt([slot('m1', 'Q1', 1440)], { dayKey: DAY, fallbackDurMin: 30 });
    expect(blocks['Q1'][0].startMin).toBe(1440);
  });
});

describe('spDayKey', () => {
  it('usa o dia da parede SP, não o UTC', () => {
    // 23:30 SP = 02:30 UTC do dia seguinte — o dia da jornada é o de cá.
    expect(spDayKey(new Date(`${DAY}T23:30:00-03:00`))).toBe(DAY);
  });
});

describe('matchBelongsToDay', () => {
  const pastMidnight = new Date(`2026-10-25T00:30:00-03:00`);

  it('o dayKey gravado manda, mesmo com o horário na madrugada seguinte', () => {
    const match = { dayKey: DAY, scheduledAt: pastMidnight };
    expect(matchBelongsToDay(match, DAY)).toBeTrue();
    expect(matchBelongsToDay(match, '2026-10-25')).toBeFalse();
  });

  it('sem dayKey gravado, cai no dia do próprio horário', () => {
    const match = { dayKey: '', scheduledAt: pastMidnight };
    expect(matchBelongsToDay(match, DAY)).toBeFalse();
    expect(matchBelongsToDay(match, '2026-10-25')).toBeTrue();
  });

  it('sem dayKey e sem horário não pertence a dia nenhum', () => {
    expect(matchBelongsToDay({ dayKey: '', scheduledAt: null }, DAY)).toBeFalse();
  });
});

describe('wallClockLabel', () => {
  it('vira o relógio na meia-noite em vez de seguir pra 24:00', () => {
    expect(wallClockLabel(1380)).toBe('23:00');
    expect(wallClockLabel(1410)).toBe('23:30');
    expect(wallClockLabel(1440)).toBe('00:00');
    expect(wallClockLabel(1470)).toBe('00:30');
    expect(wallClockLabel(1500)).toBe('01:00');
  });

  it('não mexe no que está dentro do dia', () => {
    expect(wallClockLabel(420)).toBe('07:00');
  });
});

describe('gridEndMin', () => {
  const base = { dayStartMin: 420, dayEndMin: 1440, extraMin: 0, slotMin: 30 };

  it('para no fim da jornada quando nada transborda', () => {
    expect(gridEndMin({ ...base, lastBlockEndMin: 1200 })).toBe(1440);
  });

  it('estica pra caber o que passou da meia-noite', () => {
    expect(gridEndMin({ ...base, lastBlockEndMin: 1500 })).toBe(1500);
  });

  it('arredonda pro fim do slot', () => {
    expect(gridEndMin({ ...base, lastBlockEndMin: 1490 })).toBe(1500);
  });

  it('soma a extensão manual do organizador', () => {
    expect(gridEndMin({ ...base, lastBlockEndMin: 0, extraMin: 60 })).toBe(1500);
  });

  it('não passa de 24h contadas da abertura', () => {
    expect(gridEndMin({ ...base, lastBlockEndMin: 0, extraMin: 600 })).toBe(1860);
  });

  it('sobrevive a uma jornada degenerada', () => {
    expect(gridEndMin({ ...base, dayEndMin: 300, lastBlockEndMin: 0 })).toBe(450);
  });
});

describe('tournamentDayKeys', () => {
  it('lista dias inclusivos na parede SP', () => {
    expect(
      tournamentDayKeys(
        new Date('2026-09-18T03:00:00.000Z'),
        new Date('2026-09-20T03:00:00.000Z'),
      ),
    ).toEqual(['2026-09-18', '2026-09-19', '2026-09-20']);
  });

  it('devolve um dia quando start e end caem no mesmo dia SP', () => {
    expect(
      tournamentDayKeys(
        new Date('2026-10-24T12:00:00-03:00'),
        new Date('2026-10-24T22:00:00-03:00'),
      ),
    ).toEqual(['2026-10-24']);
  });

  it('sem startAt devolve lista vazia', () => {
    expect(tournamentDayKeys(null, null)).toEqual([]);
  });
});

describe('tournamentDayKeysFromMatches', () => {
  it('inclui hoje e os dayKeys das partidas', () => {
    expect(
      tournamentDayKeysFromMatches(
        [
          { dayKey: '2026-10-25', scheduledAt: null },
          { dayKey: '', scheduledAt: new Date('2026-10-26T15:00:00-03:00') },
        ],
        '2026-10-24',
      ),
    ).toEqual(['2026-10-24', '2026-10-25', '2026-10-26']);
  });
});

describe('gridPlacement', () => {
  const opts = { dayKey: '2026-10-24', dayStartMin: 8 * 60, fallbackDurMin: 30, slotMin: 30 };
  const at = (iso: string) => new Date(`${iso}-03:00`);
  const base = { courtId: 'Q1', dayKey: '', scheduledAt: null, scheduleEndAt: null, matchStartedAt: null, matchEndedAt: null };
  const scheduled = { ...base, dayKey: '2026-10-24', scheduledAt: at('2026-10-24T09:00:00'), scheduleEndAt: at('2026-10-24T09:40:00') };

  it('partida que ainda não começou entra pelo horário agendado', () => {
    expect(gridPlacement(scheduled, opts)).toEqual({ startMin: 540, durMin: 40, actual: false, plannedStartMin: null });
  });

  it('partida iniciada SEM horário entra pela hora em que começou', () => {
    const placed = gridPlacement({ ...base, matchStartedAt: at('2026-10-24T10:07:00') }, opts);
    expect(placed).toEqual({ startMin: 607, durMin: 30, actual: true, plannedStartMin: null });
  });

  it('depois de encerrada, ocupa o que durou de fato', () => {
    const placed = gridPlacement({ ...base, matchStartedAt: at('2026-10-24T10:07:00'), matchEndedAt: at('2026-10-24T10:55:00') }, opts);
    expect(placed).toEqual({ startMin: 607, durMin: 48, actual: true, plannedStartMin: null });
  });

  it('agendada que já começou passa a valer pelo real, guardando o previsto', () => {
    const placed = gridPlacement({ ...scheduled, matchStartedAt: at('2026-10-24T09:23:10'), matchEndedAt: at('2026-10-24T09:50:40') }, opts);
    expect(placed).toEqual({ startMin: 563, durMin: 27, actual: true, plannedStartMin: 540 });
  });

  it('agendada em andamento usa a duração prevista até acabar', () => {
    const placed = gridPlacement({ ...scheduled, matchStartedAt: at('2026-10-24T09:23:10') }, opts);
    expect(placed).toEqual({ startMin: 563, durMin: 40, actual: true, plannedStartMin: 540 });
  });

  it('encerrada só com o placar lançado (sem início real) segue no horário agendado', () => {
    const placed = gridPlacement({ ...scheduled, matchEndedAt: at('2026-10-24T09:55:00') }, opts);
    expect(placed).toEqual({ startMin: 540, durMin: 40, actual: false, plannedStartMin: null });
  });

  /** O caso que apareceu em produção: 11 minutos de jogo viravam 15 no card ("fim 10:06")
   *  e o início seguinte arredondava pra cima ("10:05") — o próximo "começava antes". */
  it('partida curta não ganha fim inventado, e os horários truncam como um relógio', () => {
    const short = gridPlacement({ ...base, matchStartedAt: at('2026-10-24T09:51:09'), matchEndedAt: at('2026-10-24T10:02:37') }, opts)!;
    const next = gridPlacement({ ...base, matchStartedAt: at('2026-10-24T10:04:54') }, opts)!;
    expect(short.startMin + short.durMin).toBe(602); // 10:02
    expect(next.startMin).toBe(604); // 10:04
    expect(short.startMin + short.durMin).toBeLessThanOrEqual(next.startMin);
  });

  it('o fim nunca passa do início seguinte, qualquer que seja a fração de minuto', () => {
    for (const [start, end, nextStart] of [
      ['09:50:31', '10:04:01', '10:04:10'],
      ['09:50:59', '10:04:59', '10:05:00'],
      ['09:50:00', '10:04:30', '10:04:31'],
    ]) {
      const a = gridPlacement({ ...base, matchStartedAt: at(`2026-10-24T${start}`), matchEndedAt: at(`2026-10-24T${end}`) }, opts)!;
      const b = gridPlacement({ ...base, matchStartedAt: at(`2026-10-24T${nextStart}`) }, opts)!;
      expect(a.startMin + a.durMin).withContext(`${end} → ${nextStart}`).toBeLessThanOrEqual(b.startMin);
    }
  });

  it('sem quadra não há coluna onde desenhar', () => {
    expect(gridPlacement({ ...base, courtId: '', matchStartedAt: at('2026-10-24T10:07:00') }, opts)).toBeNull();
  });

  it('sem horário e sem início fica fora da grade', () => {
    expect(gridPlacement(base, opts)).toBeNull();
  });

  it('iniciada em outro dia não aparece nesta jornada', () => {
    expect(gridPlacement({ ...base, matchStartedAt: at('2026-10-25T10:00:00') }, opts)).toBeNull();
    expect(gridPlacement({ ...base, matchStartedAt: at('2026-10-23T22:00:00') }, opts)).toBeNull();
  });

  it('iniciada na madrugada pertence à jornada anterior', () => {
    const started = { ...base, matchStartedAt: at('2026-10-25T00:30:00') };
    expect(gridPlacement(started, opts)).toEqual({ startMin: 1470, durMin: 30, actual: true, plannedStartMin: null });
    expect(gridPlacement(started, { ...opts, dayKey: '2026-10-25' })).toBeNull();
  });

  it('mesa que abriu pouco antes da jornada encosta no topo do eixo', () => {
    const placed = gridPlacement({ ...base, matchStartedAt: at('2026-10-24T07:40:00') }, opts);
    expect(placed?.startMin).toBe(480);
  });

  it('agendada pra uma jornada e jogada em outra aparece onde foi pra quadra', () => {
    const postponed = { ...base, dayKey: '2026-10-23', scheduledAt: at('2026-10-23T16:00:00'), scheduleEndAt: at('2026-10-23T16:30:00'), matchStartedAt: at('2026-10-24T10:10:00') };
    expect(gridPlacement(postponed, opts)).toEqual({ startMin: 610, durMin: 30, actual: true, plannedStartMin: null });
    expect(gridPlacement(postponed, { ...opts, dayKey: '2026-10-23' })).toBeNull();
  });

  it('agendada pra depois da meia-noite e iniciada na madrugada segue na jornada dela', () => {
    const late = { ...base, dayKey: '2026-10-24', scheduledAt: at('2026-10-25T00:30:00'), scheduleEndAt: at('2026-10-25T01:00:00'), matchStartedAt: at('2026-10-25T00:42:00') };
    expect(gridPlacement(late, opts)).toEqual({ startMin: 1482, durMin: 30, actual: true, plannedStartMin: 1470 });
    expect(gridPlacement(late, { ...opts, dayKey: '2026-10-25' })).toBeNull();
  });
});

describe('visualDurations', () => {
  it('partida curta ganha a altura mínima quando há espaço', () => {
    expect(visualDurations([{ startMin: 591, durMin: 11 }])).toEqual([15]);
    expect(visualDurations([{ startMin: 591, durMin: 11 }, { startMin: 640, durMin: 30 }])).toEqual([15, 30]);
  });

  it('mas encolhe até o real antes de cobrir o jogo seguinte da quadra', () => {
    expect(visualDurations([{ startMin: 604, durMin: 30 }, { startMin: 591, durMin: 11 }])).toEqual([30, 13]);
    expect(visualDurations([{ startMin: 591, durMin: 11 }, { startMin: 600, durMin: 30 }])).toEqual([11, 30]);
  });

  it('não mexe em quem já tem altura suficiente', () => {
    expect(visualDurations([{ startMin: 540, durMin: 40 }, { startMin: 560, durMin: 30 }])).toEqual([40, 30]);
  });
});
