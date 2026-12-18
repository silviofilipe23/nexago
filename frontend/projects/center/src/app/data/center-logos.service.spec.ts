import { Component, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { CenterContextService } from '../core/center-context.service';
import type { CenterMember, TrainingCenter } from '../domain/models';
import { CenterAvatarComponent } from '../shell/center-avatar.component';
import { CENTER_LOGO_LOADER, CenterLogosService } from './center-logos.service';
import { httpsUrlOrNull } from './mappers';

const flush = (): Promise<void> => new Promise((r) => setTimeout(r));

const center = signal<TrainingCenter | null>(null);
const memberships = signal<CenterMember[]>([]);
let calls: string[];
let logos: Record<string, string | null>;

function setup(): void {
  calls = [];
  TestBed.configureTestingModule({
    providers: [
      provideZonelessChangeDetection(),
      { provide: CenterContextService, useValue: { center, activeMemberships: memberships } },
      {
        provide: CENTER_LOGO_LOADER,
        useValue: async (id: string) => {
          calls.push(id);
          if (id === 'erro') throw Object.assign(new Error('x'), { code: 'permission-denied' });
          return logos[id] ?? null;
        },
      },
    ],
  });
}

describe('httpsUrlOrNull', () => {
  it('só aceita https', () => {
    expect(httpsUrlOrNull(' https://x/a.png ')).toBe('https://x/a.png');
    expect(httpsUrlOrNull('http://x/a.png')).toBeNull();
    expect(httpsUrlOrNull(42)).toBeNull();
    expect(httpsUrlOrNull(undefined)).toBeNull();
  });
});

describe('CenterLogosService', () => {
  beforeEach(() => {
    logos = { outro: 'https://x/outro.png' };
    center.set({ id: 'aberto', name: 'CT Aberto', logoUrl: 'https://x/aberto.png' } as TrainingCenter);
    memberships.set([{ centerId: 'aberto' }, { centerId: 'outro' }, { centerId: 'erro' }] as CenterMember[]);
    setup();
  });

  it('centro aberto: logo ao vivo do contexto, sem leitura', async () => {
    const s = TestBed.inject(CenterLogosService);
    expect(s.byCenter('aberto')).toBe('https://x/aberto.png');
    center.update((c) => ({ ...c!, logoUrl: null }));
    expect(s.byCenter('aberto')).toBeNull();
    await flush();
    expect(calls).toEqual([]);
  });

  it('outro centro com vínculo: lê uma vez por sessão', async () => {
    const s = TestBed.inject(CenterLogosService);
    expect(s.byCenter('outro')).toBeNull();
    s.byCenter('outro');
    await flush();
    expect(s.byCenter('outro')).toBe('https://x/outro.png');
    expect(calls).toEqual(['outro']);
  });

  it('sem vínculo (convite) não lê; erro de leitura vira iniciais', async () => {
    const s = TestBed.inject(CenterLogosService);
    expect(s.byCenter('convite')).toBeNull();
    s.byCenter('erro');
    await flush();
    expect(s.byCenter('erro')).toBeNull();
    expect(calls).toEqual(['erro']);
  });
});

@Component({
  imports: [CenterAvatarComponent],
  template: `<ct-center-avatar id="aberto" name="CT Aberto" [photoUrl]="photo()" />`,
})
class HostComponent {
  readonly photo = signal<string | null | undefined>(undefined);
}

describe('CenterAvatarComponent', () => {
  beforeEach(() => {
    logos = {};
    center.set({ id: 'aberto', name: 'CT Aberto', logoUrl: 'https://x/aberto.png' } as TrainingCenter);
    memberships.set([]);
    setup();
  });

  it('mostra o logo do centro; sem logo, as iniciais', async () => {
    const f = TestBed.createComponent(HostComponent);
    await f.whenStable();
    const el = f.nativeElement as HTMLElement;
    expect(el.querySelector('img')?.getAttribute('src')).toBe('https://x/aberto.png');
    center.update((c) => ({ ...c!, logoUrl: null }));
    await f.whenStable();
    expect(el.querySelector('img')).toBeNull();
    expect(el.textContent?.trim()).toBe('CA');
  });

  it('photoUrl força a imagem (ou as iniciais, com null)', async () => {
    const f = TestBed.createComponent(HostComponent);
    f.componentInstance.photo.set(null);
    await f.whenStable();
    const el = f.nativeElement as HTMLElement;
    expect(el.querySelector('img')).toBeNull();
    f.componentInstance.photo.set('https://x/previa.png');
    await f.whenStable();
    expect(el.querySelector('img')?.getAttribute('src')).toBe('https://x/previa.png');
  });

  it('imagem que não carrega volta às iniciais', async () => {
    const f = TestBed.createComponent(HostComponent);
    await f.whenStable();
    const el = f.nativeElement as HTMLElement;
    el.querySelector('img')!.dispatchEvent(new Event('error'));
    await f.whenStable();
    expect(el.querySelector('img')).toBeNull();
    expect(el.textContent?.trim()).toBe('CA');
  });
});
