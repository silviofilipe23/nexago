import { emptyLeagueDraft, emptyStageDraft, type LeagueCreateDraft, type LeagueStageDraft } from '../../data/league-create.model';
import {
  calendarSummary,
  existingGrandFinalStage,
  grandFinalStagesCount,
  grandFinalToggleDesc,
  leaguePreview,
  maxRankingPoints,
  rankingSummary,
  seasonSummary,
  stageMetaLabel,
  stageStatusSummary,
} from './liga-resumo';

function draft(patch: Partial<LeagueCreateDraft> = {}): LeagueCreateDraft {
  return { ...emptyLeagueDraft(), ...patch };
}

function stage(order: number, patch: Partial<LeagueStageDraft> = {}): LeagueStageDraft {
  return { ...emptyStageDraft(order), ...patch };
}

describe('leaguePreview', () => {
  it('mostra nome, organização e cidade-sede', () => {
    const p = leaguePreview(draft({ name: ' Copa Goiás Beach 2026 ', organizationName: 'Federação Goiana', city: 'Goiânia', state: 'GO' }));
    expect(p.title).toBe('Copa Goiás Beach 2026');
    expect(p.hasTitle).toBeTrue();
    expect(p.sport).toBe('Vôlei de praia');
    expect(p.subtitle).toBe('Federação Goiana · Goiânia, GO');
    expect(p.coverUrl).toContain('/media/tournament-covers/');
  });

  it('cai nos textos de exemplo com o rascunho vazio', () => {
    const p = leaguePreview(draft());
    expect(p.title).toBe('Nome da liga');
    expect(p.hasTitle).toBeFalse();
    expect(p.subtitle).toBe('Circuito oficial · Ranking anual');
  });
});

describe('seasonSummary', () => {
  it('separa a Grande Final das etapas classificatórias', () => {
    expect(seasonSummary(draft({ plannedStagesCount: 6, grandFinalEnabled: true }))).toEqual({
      title: '6 etapas planejadas',
      rows: [
        { label: 'Grande Final', value: 'Incluída', tone: 'win' },
        { label: 'Etapas classificatórias', value: '5 etapas + Final' },
      ],
    });
  });

  it('sem Grande Final todas as etapas classificam', () => {
    const s = seasonSummary(draft({ plannedStagesCount: 1, grandFinalEnabled: false }));
    expect(s.title).toBe('1 etapa planejada');
    expect(s.rows).toEqual([
      { label: 'Grande Final', value: 'Não incluída', tone: 'dim' },
      { label: 'Etapas classificatórias', value: '1 etapa' },
    ]);
  });
});

describe('rankingSummary', () => {
  it('estima o teto pelas etapas que contam (4 melhores × 450)', () => {
    const d = draft();
    expect(maxRankingPoints(d)).toBe(1800);
    expect(rankingSummary(d)).toEqual({
      title: '4 melhores de 6 etapas',
      rows: [
        { label: 'Campeão por etapa', value: '450 pts', tone: 'mono' },
        { label: 'Pontuação máxima', value: '1.800 pts', tone: 'accent' },
        { label: 'Grande Final', value: 'Top 16 do ranking', tone: 'win' },
      ],
    });
  });

  it('"todas contam" soma as classificatórias e respeita a tabela editada', () => {
    const d = draft({ countingStagesMode: 'allStages', plannedStagesCount: 8, rankingPointsByPlace: { '1': 500 } });
    expect(maxRankingPoints(d)).toBe(3500);
  });

  it('não conta mais etapas do que as planejadas', () => {
    expect(maxRankingPoints(draft({ plannedStagesCount: 3, grandFinalEnabled: true }))).toBe(900);
  });

  it('mostra os convites só com Grande Final', () => {
    const rows = rankingSummary(draft({ wildcardEnabled: true, wildcardSpots: 2 })).rows;
    expect(rows.at(-1)).toEqual({ label: 'Convites', value: '+2 vagas' });
    const noFinal = rankingSummary(draft({ grandFinalEnabled: false, wildcardEnabled: true })).rows;
    expect(noFinal.map((r) => r.value)).toContain('Sem Grande Final');
    expect(noFinal.map((r) => r.label)).not.toContain('Convites');
  });
});

describe('calendarSummary', () => {
  it('conta definidas e em aberto contra o planejado', () => {
    const defined = stage(1, { locationName: 'Arena ErreJota', startAt: new Date(2026, 11, 21) });
    expect(calendarSummary(draft({ stages: [defined, stage(2)] }))).toEqual({
      title: '2 de 6 etapas',
      rows: [
        { label: 'Etapas definidas', value: '1 etapa', tone: 'win' },
        { label: 'Em aberto', value: '5 etapas' },
      ],
    });
  });

  it('com mais etapas do que o planejado, o total acompanha o calendário', () => {
    const stages = [1, 2, 3].map((n) => stage(n));
    expect(calendarSummary(draft({ plannedStagesCount: 2, stages })).title).toBe('3 de 3 etapas');
  });
});

describe('stageMetaLabel / stageStatusSummary', () => {
  it('etapa com local e data nasce publicada', () => {
    const s = stage(1, { locationName: 'Arena ErreJota', startAt: new Date(2026, 11, 21), endAt: new Date(2026, 11, 22), isGrandFinal: true });
    expect(stageMetaLabel(s)).toBe('Arena ErreJota · 21 de dez. – 22 de dez. · Publicada com a liga');
    expect(stageStatusSummary(s, 'Copa Goiás')).toEqual({
      title: 'Copa Goiás · Etapa 1',
      rows: [
        { label: 'Situação ao publicar', value: 'Torneio publicado', tone: 'win' },
        { label: 'Tipo', value: 'Grande Final', tone: 'accent' },
      ],
    });
  });

  it('etapa sem local fica planejada', () => {
    const s = stage(3, { name: ' Etapa Anápolis ' });
    expect(stageMetaLabel(s)).toBe('Local a definir · Data a definir · Planejada');
    const summary = stageStatusSummary(s, '');
    expect(summary.title).toBe('Etapa Anápolis');
    expect(summary.rows[0]).toEqual({ label: 'Situação ao publicar', value: 'Planejada (pendente)', tone: 'dim' });
    expect(summary.rows[1]).toEqual({ label: 'Tipo', value: 'Etapa classificatória', tone: undefined });
  });

  it('aceita outro rótulo para a etapa incompleta (Nova etapa não publica sem local e data)', () => {
    const summary = stageStatusSummary(stage(2), 'Copa Goiás', 'Falta local e data');
    expect(summary.title).toBe('Copa Goiás · Etapa 2');
    expect(summary.rows[0]).toEqual({ label: 'Situação ao publicar', value: 'Falta local e data', tone: 'dim' });
  });

  it('encontra a Grande Final já definida na liga', () => {
    const final = { ...stage(3), isGrandFinal: true, name: 'Final de Goiânia' };
    expect(existingGrandFinalStage([stage(1), final, stage(2)])).toBe(final);
    expect(existingGrandFinalStage([stage(1), stage(2)])).toBeNull();
  });

  it('descreve o switch da Grande Final conforme a liga já tenha uma', () => {
    expect(grandFinalToggleDesc(null)).toBe('Fecha a temporada — recebe os classificados do ranking.');
    expect(grandFinalToggleDesc({ ...stage(3), isGrandFinal: true, name: 'Final de Goiânia' })).toBe(
      'Esta liga já tem uma Grande Final: Final de Goiânia.',
    );
    expect(grandFinalToggleDesc({ ...stage(4), isGrandFinal: true })).toBe('Esta liga já tem uma Grande Final: Etapa 4.');
  });

  it('ignora a etapa em edição ao procurar a Grande Final', () => {
    const final = { ...stage(3), id: 'final', isGrandFinal: true };
    expect(existingGrandFinalStage([stage(1), final], 'final')).toBeNull();
    expect(existingGrandFinalStage([stage(1), final], 'outra')).toBe(final);
  });

  it('conta as etapas marcadas como Grande Final', () => {
    expect(grandFinalStagesCount([stage(1), stage(2)])).toBe(0);
    expect(grandFinalStagesCount([{ ...stage(1), isGrandFinal: true }, { ...stage(2), isGrandFinal: true }])).toBe(2);
  });
});
