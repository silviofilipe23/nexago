import { Component, input, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, convertToParamMap, provideRouter } from '@angular/router';
import { parseLadderEntry, parseLadderSummary, type LadderEntry, type LadderSummary } from '@nexago/ladders';
import { AuthService } from '../auth/auth.service';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { LADDER_API, type LadderApi } from './data/ladder-api';
import { EscadaInviteComponent } from './escada-invite.component';

@Component({ selector: 'app-at-panel-shell', template: '<ng-content />' })
class PanelShellStubComponent {
  readonly userName = input('Atleta');
  readonly guest = input(false);
}

const LADDER_ID = 'L7Kq2AbCdEfGhIjKlMnO';
const TOKEN = 'Ab3_-Ab3_-Ab3_-Ab3_-Ab';

function ladder(over: Record<string, unknown> = {}): LadderSummary {
  return parseLadderSummary(LADDER_ID, {
    name: 'Escada de Padel do Clube',
    sport: 'padel',
    status: 'draft',
    firstRoundStartsOn: '2027-02-01',
    divisions: [{ id: 'masc', label: 'Masculino', categories: ['A', 'B'] }],
    ...over,
  });
}

const INVITED: LadderEntry = parseLadderEntry('inv_Ab3_-Ab3_-Ab', {
  uid: null,
  divisionId: 'masc',
  category: 'B',
  status: 'invited',
  name: 'Caio Rocha',
  position: 4,
});

describe('EscadaInviteComponent', () => {
  let api: jasmine.SpyObj<LadderApi>;

  async function render(opts: { doc: LadderSummary | null; entry?: LadderEntry | null; token?: string }) {
    api = jasmine.createSpyObj<LadderApi>('LadderApi', [
      'watchLadder',
      'watchEntries',
      'fetchLadder',
      'fetchRound',
      'fetchRoundGroups',
      'fetchEntry',
      'join',
    ]);
    api.fetchLadder.and.resolveTo(opts.doc);
    api.fetchEntry.and.resolveTo(opts.entry ?? null);
    const user = { uid: 'u9', displayName: 'Caio R.', email: 'caio@example.com' };
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: LADDER_API, useValue: api },
        { provide: AuthService, useValue: { user: signal(user), authReady: signal(true), isAuthenticated: signal(true) } },
        {
          provide: ActivatedRoute,
          useValue: {
            snapshot: { paramMap: convertToParamMap({ ladderId: LADDER_ID, token: opts.token ?? TOKEN }) },
          },
        },
      ],
    }).overrideComponent(EscadaInviteComponent, {
      remove: { imports: [AtPanelShellComponent] },
      add: { imports: [PanelShellStubComponent] },
    });
    const fixture = TestBed.createComponent(EscadaInviteComponent);
    const detect = async () => {
      await fixture.whenStable();
      await new Promise((resolve) => setTimeout(resolve));
      await fixture.whenStable();
    };
    await detect();
    return { host: fixture.nativeElement as HTMLElement, detect };
  }

  const text = (host: HTMLElement) => host.textContent!.replace(/\s+/g, ' ');
  const button = (host: HTMLElement, label: string) =>
    Array.from(host.querySelectorAll('button')).find((b) => b.textContent!.includes(label));

  it('mostra com que nome e posição o atleta foi importado, e a conta que vai entrar', async () => {
    const { host } = await render({ doc: ladder(), entry: INVITED });
    expect(api.fetchEntry).toHaveBeenCalledWith(LADDER_ID, 'inv_Ab3_-Ab3_-Ab');
    expect(text(host)).toContain('Convite para o Escada de Padel do Clube');
    expect(text(host)).toContain('Caio Rocha');
    expect(text(host)).toContain('4º');
    expect(text(host)).toContain('B · Masculino');
    expect(text(host)).toContain('Aceite antes da 1ª rodada');
    expect(text(host)).toContain('caio@example.com');
  });

  it('aceita pelo token e mostra o resultado', async () => {
    const { host, detect } = await render({ doc: ladder(), entry: INVITED });
    api.join.and.resolveTo({ ladderId: LADDER_ID, newcomer: false });
    button(host, 'Aceitar convite')!.click();
    await detect();
    expect(api.join).toHaveBeenCalledWith({ token: TOKEN });
    expect(text(host)).toContain('Você entrou no ranking');
    expect(host.querySelector(`a[href="/ranking-escada/${LADDER_ID}"]`)).not.toBeNull();
  });

  it('quem já está no ranking não vê erro', async () => {
    const { host, detect } = await render({ doc: ladder(), entry: INVITED });
    api.join.and.rejectWith({ code: 'functions/already-exists', message: 'Você já está neste ranking.' });
    button(host, 'Aceitar convite')!.click();
    await detect();
    expect(text(host)).toContain('Você já está neste ranking com esta conta.');
  });

  it('convite usado mostra a frase do servidor', async () => {
    const { host, detect } = await render({ doc: ladder({ status: 'running', currentRound: 2 }), entry: null });
    expect(text(host)).toContain('O ranking já começou');
    api.join.and.rejectWith({ code: 'functions/failed-precondition', message: 'Convite já usado.' });
    button(host, 'Aceitar convite')!.click();
    await detect();
    expect(text(host)).toContain('Convite já usado.');
  });

  it('ranking encerrado não deixa aceitar', async () => {
    const { host } = await render({ doc: ladder({ status: 'closed' }), entry: INVITED });
    expect(text(host)).toContain('Este ranking já terminou');
    expect(button(host, 'Aceitar convite')).toBeUndefined();
  });

  it('token malformado não consulta nada', async () => {
    const { host } = await render({ doc: ladder(), token: 'x' });
    expect(api.fetchLadder).not.toHaveBeenCalled();
    expect(text(host)).toContain('Convite não encontrado');
  });
});
