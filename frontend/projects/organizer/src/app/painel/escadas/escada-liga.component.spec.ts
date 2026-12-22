import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { EscadaLigaComponent } from './escada-liga.component';
import { parseLadderSummary } from './escada.model';

describe('EscadaLigaComponent', () => {
  async function render() {
    await TestBed.configureTestingModule({
      imports: [EscadaLigaComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    const fixture = TestBed.createComponent(EscadaLigaComponent);
    fixture.componentRef.setInput(
      'ladder',
      parseLadderSummary('l1', {
        name: 'Liga', status: 'running', firstRoundStartsOn: '2027-02-01', roundDurationDays: 21, currentRound: 2, finalRound: 3,
      }),
    );
    await fixture.whenStable();
    return { fixture, host: fixture.nativeElement as HTMLElement };
  }

  it('lista uma etapa por rodada, com a situação de cada uma', async () => {
    const { host } = await render();
    const rows = [...host.querySelectorAll('.og-row')].map((r) => r.textContent!.replace(/\s+/g, ' ').trim());
    expect(rows.length).toBe(3);
    expect(rows[0]).toContain('Rodada 1');
    expect(rows[0]).toContain('Concluída');
    expect(rows[1]).toContain('Em andamento');
    expect(rows[2]).toContain('Programada');
  });

  it('só libera "Salvar" depois de uma mudança', async () => {
    const { fixture, host } = await render();
    const save = () => host.querySelector('.og-liga-foot button') as HTMLButtonElement;
    expect(save().disabled).toBeTrue();
    (host.querySelector('og-toggle-row') as HTMLElement).click();
    await fixture.whenStable();
    expect(save().disabled).toBeFalse();
    expect(host.textContent).toContain('Só quem tem o link');
  });
});
