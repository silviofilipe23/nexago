import { emptyTournamentDraft, type TournamentCreateDraft } from '../../data/tournament-create.model';
import { identityPreview } from './identidade-previa';

function draft(patch: Partial<TournamentCreateDraft> = {}): TournamentCreateDraft {
  return { ...emptyTournamentDraft(), ...patch };
}

describe('identityPreview', () => {
  it('mostra nome, descrição e o local/período do passo 2', () => {
    const p = identityPreview(
      draft({
        name: ' Copa VH de Vôlei de Praia 2027 ',
        description: ' Etapas masculinas e femininas. ',
        city: 'Aparecida de Goiânia',
        state: 'GO',
        startAt: new Date(2027, 0, 23),
        endAt: new Date(2027, 0, 24),
      }),
      'https://cdn.exemplo/capa.webp',
      'Vôlei de praia',
    );

    expect(p).toEqual({
      coverUrl: 'https://cdn.exemplo/capa.webp',
      sport: 'Vôlei de praia',
      title: 'Copa VH de Vôlei de Praia 2027',
      hasTitle: true,
      description: 'Etapas masculinas e femininas.',
      hasDescription: true,
      place: 'Aparecida de Goiânia, GO · 23/01 → 24/01/2027',
    });
  });

  it('sem capa enviada, cai na arte do esporte', () => {
    const p = identityPreview(draft({ sport: 'footvolley', sportRaw: null }), null, 'Futevôlei');

    expect(p.coverUrl).toBe('/media/tournament-covers/futevolei.webp');
  });

  it('rascunho em branco mostra os textos de exemplo e aponta pro passo 2', () => {
    const p = identityPreview(draft({ name: '  ', description: '', city: '', state: '', startAt: null }), null, 'Vôlei de praia');

    expect(p.title).toBe('Nome do torneio');
    expect(p.hasTitle).toBeFalse();
    expect(p.hasDescription).toBeFalse();
    expect(p.place).toBe('Local e datas no passo 2');
  });

  it('só a data definida: o período aparece sozinho', () => {
    const p = identityPreview(draft({ city: '', state: '', startAt: new Date(2027, 0, 23), endAt: null }), null, 'Padel');

    expect(p.place).toBe('23/01/2027');
  });
});
