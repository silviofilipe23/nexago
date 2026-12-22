import { kobBuildFinalPayload, kobBuildSecondStagePayload } from './organizer-ops.service';

describe('payload das fases do Rei/Rainha da Praia', () => {
  const BASE = { tournamentId: ' t1 ', categoryId: ' rei ' };

  it('segunda fase: omite a ordem quando não houve empate no corte', () => {
    expect(kobBuildSecondStagePayload(BASE)).toEqual({ tournamentId: 't1', categoryId: 'rei' });
  });

  it('segunda fase: manda a ordem confirmada', () => {
    expect(kobBuildSecondStagePayload({ ...BASE, confirmedOrder: ['a', 'b'] })['confirmedOrder']).toEqual(['a', 'b']);
  });

  it('final: manda os parceiros e só manda a ordem confirmada quando houver', () => {
    expect(kobBuildFinalPayload({ ...BASE, partners: ['c', 'd'] })).toEqual({ tournamentId: 't1', categoryId: 'rei', partners: ['c', 'd'] });
    expect(kobBuildFinalPayload({ ...BASE, partners: ['c', 'd'], confirmedOrder: ['a', 'b'] })['confirmedOrder']).toEqual(['a', 'b']);
  });
});
