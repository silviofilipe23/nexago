import { Component, provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { ModalComponent, PersonComponent } from './kit';
import { PhotoViewerComponent, PhotoViewerService } from './photo-viewer';

function make(inputs: Record<string, unknown>) {
  const f = TestBed.createComponent(PersonComponent);
  for (const [k, v] of Object.entries(inputs)) f.componentRef.setInput(k, v);
  f.detectChanges();
  return f;
}

describe('ct-person com foto', () => {
  beforeEach(() => TestBed.configureTestingModule({
    imports: [PersonComponent, PhotoViewerComponent],
    providers: [provideZonelessChangeDetection()],
  }));

  it('sem foto: iniciais e nada de botão', () => {
    const el: HTMLElement = make({ name: 'Ana Souza', zoomable: true }).nativeElement;
    expect(el.querySelector('[role=button]')).toBeNull();
    expect(el.querySelector('img')).toBeNull();
    expect(el.textContent).toContain('AS');
  });

  it('com foto e sem zoom: só mostra a foto', () => {
    const el: HTMLElement = make({ name: 'Ana Souza', photoUrl: 'https://x/a.jpg' }).nativeElement;
    expect(el.querySelector('img')?.getAttribute('src')).toBe('https://x/a.jpg');
    expect(el.querySelector('[role=button]')).toBeNull();
  });

  it('com foto e zoom: clique abre o visualizador; Esc fecha', () => {
    const el: HTMLElement = make({ name: 'Ana Souza', photoUrl: 'https://x/a.jpg', zoomable: true }).nativeElement;
    const viewer = TestBed.inject(PhotoViewerService);
    (el.querySelector('[role=button]') as HTMLElement).click();
    expect(viewer.current()).toEqual({ url: 'https://x/a.jpg', name: 'Ana Souza', role: 'Atleta' });

    const v = TestBed.createComponent(PhotoViewerComponent);
    v.detectChanges();
    const ve: HTMLElement = v.nativeElement;
    expect(ve.querySelector('figure img')?.getAttribute('src')).toBe('https://x/a.jpg');
    expect(ve.textContent).toContain('Ana Souza');
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));
    v.detectChanges();
    expect(viewer.current()).toBeNull();
    expect(ve.querySelector('figure')).toBeNull();
  });

  it('foto quebrada volta para as iniciais', () => {
    const f = make({ name: 'Ana Souza', photoUrl: 'https://x/a.jpg', zoomable: true });
    const img = (f.nativeElement as HTMLElement).querySelector('img')!;
    img.dispatchEvent(new Event('error'));
    f.detectChanges();
    expect((f.nativeElement as HTMLElement).querySelector('[role=button]')).toBeNull();
    expect((f.nativeElement as HTMLElement).textContent).toContain('AS');
  });

  it('dentro de uma linha clicável: amplia a foto sem acionar a linha', () => {
    const el: HTMLElement = make({ name: 'Ana Souza', photoUrl: 'https://x/a.jpg', zoomable: true }).nativeElement;
    const row = document.createElement('a');
    row.href = '#linha';
    let rowClicks = 0;
    row.addEventListener('click', () => rowClicks++);
    row.appendChild(el);
    document.body.appendChild(row);
    const ev = new MouseEvent('click', { bubbles: true, cancelable: true });
    el.querySelector('[role=button]')!.dispatchEvent(ev);
    row.remove();
    expect(rowClicks).toBe(0);
    expect(ev.defaultPrevented).toBeTrue();
    expect(TestBed.inject(PhotoViewerService).current()?.url).toBe('https://x/a.jpg');
  });

  it('teclado: Enter no avatar abre a foto', () => {
    const el: HTMLElement = make({ name: 'Ana Souza', photoUrl: 'https://x/a.jpg', zoomable: true }).nativeElement;
    el.querySelector('[role=button]')!.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
    expect(TestBed.inject(PhotoViewerService).current()?.name).toBe('Ana Souza');
  });

  it('avatarOnly: só o avatar, o nome segue no rótulo', () => {
    const el: HTMLElement = make({ name: 'Ana Souza', photoUrl: 'https://x/a.jpg', zoomable: true, avatarOnly: true }).nativeElement;
    expect(el.querySelector('.nm')).toBeNull();
    expect(el.querySelector('[role=button]')?.getAttribute('aria-label')).toBe('Ver foto de Ana Souza');
  });

  it('Esc com a foto aberta fecha só a foto, não o modal de baixo', () => {
    const v = TestBed.createComponent(PhotoViewerComponent);
    v.detectChanges();
    let modalClosed = 0;
    const modalEsc = (e: KeyboardEvent) => { if (e.key === 'Escape') modalClosed++; };
    document.addEventListener('keydown', modalEsc);
    const viewer = TestBed.inject(PhotoViewerService);
    viewer.open({ url: 'https://x/a.jpg', name: 'Ana Souza', role: 'Atleta' });
    document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    expect(viewer.current()).toBeNull();
    expect(modalClosed).toBe(0);
    // Sem foto aberta o Esc volta a ser do modal.
    document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    expect(modalClosed).toBe(1);
    document.removeEventListener('keydown', modalEsc);
  });

  it('modal: avatar do professor no cabeçalho ([lead]) amplia sem fechar o modal', () => {
    @Component({
      imports: [ModalComponent, PersonComponent],
      template: `<ct-modal title="Ana Souza" (closed)="closed = closed + 1">
        <ct-person lead avatarOnly name="Ana Souza" photoUrl="https://x/a.jpg" [zoomable]="true" zoomRole="Professor" />
        corpo
      </ct-modal>`,
    })
    class Host {
      closed = 0;
    }
    const f = TestBed.createComponent(Host);
    f.detectChanges();
    const head = (f.nativeElement as HTMLElement).querySelector('.modal .head')!;
    const av = head.querySelector('ct-person [role=button]') as HTMLElement;
    expect(av).not.toBeNull();
    av.click();
    expect(TestBed.inject(PhotoViewerService).current()).toEqual({ url: 'https://x/a.jpg', name: 'Ana Souza', role: 'Professor' });
    expect(f.componentInstance.closed).toBe(0);
  });
});
