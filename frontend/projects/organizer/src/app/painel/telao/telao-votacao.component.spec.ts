import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import type { VotingStandings } from '../data/tournament-voting';
import { TelaoVotacaoViewComponent } from './telao-votacao.component';

function standing(over: Partial<VotingStandings>): VotingStandings {
  return {
    tournamentId: 't1',
    categoryId: 'c1',
    phase: 'open',
    awardLabel: 'Melhor jogador da competição',
    prizeText: 'R$ 200,00 + Medalha',
    candidateCount: 32,
    candidates: [],
    voterCount: 10,
    leaders: [
      { uid: 'u1', name: 'Rafael Moura', photoUrl: null, teamLabel: '', pct: 34 },
      { uid: 'u2', name: 'Caio Brandão', photoUrl: null, teamLabel: '', pct: 22 },
      { uid: 'u3', name: 'Diego Furtado', photoUrl: null, teamLabel: '', pct: 14 },
    ],
    othersCount: null,
    othersPct: null,
    winners: [],
    sharedPrize: false,
    finalRows: [],
    athleteVoters: null,
    athleteTotal: null,
    publicVoters: null,
    openedAtMs: null,
    closedAtMs: null,
    announcedAtMs: null,
    ...over,
  };
}

async function mount(inputs: Record<string, unknown>) {
  TestBed.configureTestingModule({ imports: [TelaoVotacaoViewComponent], providers: [provideZonelessChangeDetection()] });
  const fixture = TestBed.createComponent(TelaoVotacaoViewComponent);
  for (const [k, v] of Object.entries(inputs)) fixture.componentRef.setInput(k, v);
  await fixture.whenStable();
  return fixture.nativeElement as HTMLElement;
}

const base = { eventName: 'Copa Areia Dourada', categoryName: 'Iniciante Masculino', qrUrl: 'data:image/svg+xml;base64,AAA', link: 'atleta.nexago.com.br/votacao/t1/c1' };

describe('TelaoVotacaoViewComponent', () => {
  it('open: QR, prêmio, top 3 com % e título', async () => {
    const el = await mount({ ...base, standing: standing({}) });
    const text = el.textContent ?? '';
    expect(text).toContain('Vote no melhor jogador da competição');
    expect(text).toContain('Copa Areia Dourada · Iniciante Masculino');
    expect(text).toContain('Vale R$ 200,00 + Medalha');
    expect(text).toContain('Votação aberta');
    expect(text).toContain('Rafael Moura');
    expect(text).toContain('34%');
    expect(text).toContain('Aponte a câmera');
    expect(el.querySelector('img[alt="QR code da votação"]')?.getAttribute('src')).toBe(base.qrUrl);
  });

  it('final_stretch: placar escondido e nenhum %', async () => {
    const el = await mount({ ...base, standing: standing({ phase: 'final_stretch', leaders: [] }) });
    const text = el.textContent ?? '';
    expect(text).toContain('Placar escondido · resultado na premiação');
    expect(text).not.toContain('%');
    expect(el.querySelector('img[alt="QR code da votação"]')).not.toBeNull();
  });

  it('final_stretch mesmo com leaders no doc não mostra %', async () => {
    const el = await mount({ ...base, standing: standing({ phase: 'final_stretch' }) });
    expect(el.textContent).not.toContain('%');
    expect(el.textContent).not.toContain('Rafael Moura');
  });

  it('categoria feminina: título com "jogadora" (do awardLabel)', async () => {
    const el = await mount({ ...base, standing: standing({ awardLabel: 'Melhor jogadora da competição' }) });
    expect(el.textContent).toContain('Vote na melhor jogadora da competição');
    expect(el.textContent).not.toContain('melhor jogador ');
  });

  it('open sem ninguém na frente ainda: "Seja o primeiro a votar"', async () => {
    const el = await mount({ ...base, standing: standing({ leaders: [] }) });
    expect(el.textContent).toContain('Seja o primeiro a votar');
    expect(el.textContent).not.toContain('%');
  });

  it('open com líderes não mostra o vazio', async () => {
    const el = await mount({ ...base, standing: standing({}) });
    expect(el.textContent).not.toContain('Seja o primeiro a votar');
  });

  it('sem votação aberta: estado vazio', async () => {
    const el = await mount({ ...base, standing: null });
    expect(el.textContent).toContain('Nenhuma votação aberta agora');
  });
});
