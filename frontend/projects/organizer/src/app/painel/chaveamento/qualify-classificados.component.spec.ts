import { provideZonelessChangeDetection } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import type { PromoteNotice } from '../eventos/qualify-category-view';
import { QualifyClassificadosComponent } from './qualify-classificados.component';

describe('QualifyClassificadosComponent — aviso depois de classificar', () => {
  let fixture: ComponentFixture<QualifyClassificadosComponent>;

  async function mount(notice: PromoteNotice | null): Promise<HTMLElement> {
    await TestBed.configureTestingModule({
      imports: [QualifyClassificadosComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    fixture = TestBed.createComponent(QualifyClassificadosComponent);
    fixture.componentRef.setInput('notice', notice);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  const noticeEl = (el: HTMLElement): HTMLElement | null => el.querySelector('[data-testid="qualify-notice"]');

  it('sem aviso: não renderiza nada', async () => {
    const el = await mount(null);
    expect(noticeEl(el)).toBeNull();
  });

  const cases: Array<{ kind: PromoteNotice['kind']; role: string }> = [
    { kind: 'success', role: 'status' },
    { kind: 'info', role: 'status' },
    { kind: 'warning', role: 'status' },
    { kind: 'error', role: 'alert' },
  ];

  for (const { kind, role } of cases) {
    it(`aviso "${kind}": estilo próprio e role="${role}"`, async () => {
      const el = await mount({ kind, message: `mensagem ${kind}` });
      const notice = noticeEl(el)!;

      expect(notice.textContent?.trim()).toBe(`mensagem ${kind}`);
      expect(notice.classList).toContain(`is-${kind}`);
      for (const other of cases.filter((c) => c.kind !== kind)) {
        expect(notice.classList).not.toContain(`is-${other.kind}`);
      }
      expect(notice.getAttribute('role')).toBe(role);
    });
  }
});
