import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { EscadaConvitesComponent } from './escada-convites.component';

const LADDER_ID = 'L7Kq2AbCdEfGhIjKlMnO';
const INVITE = { entryId: 'inv_Ab3_-Ab3_-Ab', name: 'Caio Rocha', token: 'Ab3_-Ab3_-Ab3_-Ab3_-Ab' };
const INVITE_URL = `https://atleta.nexago.com.br/ranking-escada/${LADDER_ID}/convite/${INVITE.token}`;

describe('EscadaConvitesComponent', () => {
  let fixture: ComponentFixture<EscadaConvitesComponent>;
  let host: HTMLElement;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [EscadaConvitesComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    fixture = TestBed.createComponent(EscadaConvitesComponent);
    fixture.componentRef.setInput('invites', [INVITE]);
    fixture.componentRef.setInput('ladderId', LADDER_ID);
    fixture.componentRef.setInput('ladderName', 'Escada de Padel');
    fixture.componentRef.setInput('status', 'draft');
    await fixture.whenStable();
    host = fixture.nativeElement as HTMLElement;
  });

  const copyButton = () => host.querySelector<HTMLButtonElement>('button[aria-label^="Copiar o link"]')!;
  const settle = async () => {
    await new Promise((resolve) => setTimeout(resolve));
    await fixture.whenStable();
  };

  it('o WhatsApp leva a mensagem com o link do convite', () => {
    const link = host.querySelector<HTMLAnchorElement>('a[aria-label^="Mandar o convite"]')!;
    const text = decodeURIComponent(new URL(link.href).searchParams.get('text')!);
    expect(text).toContain('Oi, Caio!');
    expect(text).toContain('Escada de Padel');
    expect(text).toContain(INVITE_URL);
  });

  it('copia o link e mostra "Copiado"', async () => {
    const write = spyOn(navigator.clipboard, 'writeText').and.resolveTo();
    copyButton().click();
    await settle();
    expect(write).toHaveBeenCalledWith(INVITE_URL);
    expect(copyButton().textContent).toContain('Copiado');
    expect(host.querySelector('[role="alert"]')).toBeNull();
  });

  it('quando o navegador recusa a cópia, avisa e mostra o link para copiar à mão', async () => {
    spyOn(navigator.clipboard, 'writeText').and.rejectWith(new DOMException('Write permission denied.', 'NotAllowedError'));
    copyButton().click();
    await settle();
    const alert = host.querySelector('[role="alert"]')!;
    expect(alert.textContent).toContain('O navegador não deixou copiar');
    expect(alert.querySelector<HTMLInputElement>('input')!.value).toBe(INVITE_URL);
    expect(copyButton().textContent).toContain('Copiar link');
  });

  it('o texto muda quando a 1ª rodada já saiu', async () => {
    fixture.componentRef.setInput('status', 'running');
    await fixture.whenStable();
    expect(host.textContent).toContain('A 1ª rodada já saiu');
  });
});
