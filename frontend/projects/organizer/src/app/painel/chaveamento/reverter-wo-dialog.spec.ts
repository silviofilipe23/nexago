import { revertWalkoverMessage } from './reverter-wo-dialog.component';

describe('revertWalkoverMessage', () => {
  const base = { team1Label: 'Ana / Bia', team2Label: 'Cris / Duda', winnerSide: 1 as const, matchType: 'knockout' };

  it('diz quem sai da próxima fase da chave', () => {
    const msg = revertWalkoverMessage(base);
    expect(msg).toContain('Ana / Bia sai da próxima fase da chave.');
    expect(msg).toContain('volta para "agendada"');
  });

  it('na final, avisa que o campeão é desfeito', () => {
    const msg = revertWalkoverMessage({ ...base, matchType: 'Final' });
    expect(msg).toContain('O campeão da categoria é desfeito.');
    expect(msg).not.toContain('próxima fase');
  });
});
