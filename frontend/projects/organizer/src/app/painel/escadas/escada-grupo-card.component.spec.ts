import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { EscadaGrupoCardComponent } from './escada-grupo-card.component';
import { parseLadderGroup, type LadderGroup } from './escada-rodada.model';

function group(patch: Record<string, unknown> = {}): LadderGroup {
  return parseLadderGroup('1_masculino_2', {
    round: 1,
    divisionId: 'masculino',
    index: 2,
    athleteIds: ['p1', 'p2', 'p3', 'p4'],
    athletes: ['Ana Um', 'Bia Dois', 'Caio Três', 'Davi Quatro'].map((name, i) => ({ uid: `p${i + 1}`, name, category: 'B' })),
    responsibleId: 'p4',
    games: [{ sideA: ['p1', 'p4'], sideB: ['p2', 'p3'], sets: [] }],
    proposals: [],
    walkovers: [],
    resultStatus: 'none',
    status: 'open',
    ...patch,
  });
}

describe('EscadaGrupoCardComponent', () => {
  let fixture: ComponentFixture<EscadaGrupoCardComponent>;
  let host: HTMLElement;

  async function render(g: LadderGroup): Promise<void> {
    fixture.componentRef.setInput('group', g);
    await fixture.whenStable();
  }

  const rows = () => [...host.querySelectorAll('li')].map((li) => li.textContent!.replace(/\s+/g, ' ').trim());

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [EscadaGrupoCardComponent],
      providers: [provideZonelessChangeDetection(), provideRouter([])],
    }).compileComponents();
    fixture = TestBed.createComponent(EscadaGrupoCardComponent);
    fixture.componentRef.setInput('ladderId', 'L1');
    host = fixture.nativeElement as HTMLElement;
  });

  it('abre a tela do grupo e marca só quem marca o jogo', async () => {
    await render(group());
    expect(host.querySelector('a')!.getAttribute('href')).toBe('/painel/escadas/L1/grupos/1_masculino_2');
    expect(host.textContent).toContain('Grupo 2');
    expect(host.textContent).toContain('4 atletas');
    expect(host.textContent).toContain('Sem proposta');
    expect(rows().filter((r) => r.includes('Marca'))).toEqual([jasmine.stringContaining('Davi Quatro')]);
    expect(host.textContent).toContain('Davi Quatro ainda não propôs data');
  });

  it('mostra quem levou W.O. na linha do atleta', async () => {
    await render(group({ walkovers: [{ uid: 'p2', reason: 'no_answer' }] }));
    expect(rows().filter((r) => r.includes('W.O.'))).toEqual([jasmine.stringContaining('Bia Dois')]);
  });

  it('com placar lançado, mostra o placar dos jogos', async () => {
    await render(
      group({ resultStatus: 'confirmed', games: [{ sideA: ['p1', 'p4'], sideB: ['p2', 'p3'], sets: [{ a: 6, b: 7, tb: { a: 5, b: 7 } }] }] }),
    );
    expect(host.textContent).toContain('Placar confirmado');
    expect(host.textContent).toContain('6×7 (5-7)');
    expect(host.textContent).not.toContain('ainda não propôs data');
  });

  it('com a cobrança liberada, o botão avisa a tela e fica fora do link do grupo', async () => {
    let asked = 0;
    fixture.componentInstance.remind.subscribe(() => asked++);
    fixture.componentRef.setInput('reminder', { kind: 'available' });
    await render(group());
    const button = host.querySelector('button')!;
    expect(button.textContent).toContain('Cobrar data');
    expect(button.closest('a')).toBeNull();
    button.click();
    expect(asked).toBe(1);
    fixture.componentRef.setInput('reminding', true);
    await fixture.whenStable();
    expect(button.disabled).toBeTrue();
  });

  it('dentro das 24h, mostra quando o lembrete saiu e não deixa cobrar', async () => {
    fixture.componentRef.setInput('reminder', { kind: 'cooldown', sentAtMs: Date.UTC(2027, 0, 5, 12, 40) });
    await render(group());
    expect(host.querySelector('button')).toBeNull();
    expect(host.textContent).toContain('Lembrete enviado ter, 05/01 às 09:40');
  });
});
