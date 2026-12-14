import { ChangeDetectionStrategy, Component, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { OgFormFieldComponent } from './form-field.component';
import { OgRadioRowComponent } from './radio-row.component';
import { OgSelectChipsComponent } from './select-chips.component';
import { OgStepperStaticComponent } from './stepper-static.component';
import { OgToggleRowComponent } from './toggle-row.component';

/** Os controles dos wizards precisam ser alcançáveis e acionáveis pelo teclado e nomeados para
 *  leitor de tela. Antes eram `<span (click)>`: o Tab pulava todos eles. */
@Component({
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgFormFieldComponent, OgSelectChipsComponent, OgStepperStaticComponent, OgToggleRowComponent, OgRadioRowComponent],
  template: `
    <og-form-field label="Nome">
      <input class="og-input-el" />
    </og-form-field>
    <og-form-field label="Início" for="inicio-x">
      <input id="inicio-x" />
    </og-form-field>
    <og-form-field label="Gênero">
      <og-select-chips [options]="['Masculino', 'Feminino']" [active]="gender()" (changed)="gender.set($event)" />
    </og-form-field>
    <og-stepper-static label="Vagas" [value]="'' + spots()" [disabled]="stepperOff()" (bump)="spots.set(spots() + $event)" />
    <og-toggle-row title="Final em MD5" desc="Melhor de 5 sets." [on]="md5()" [disabled]="toggleOff()" (toggled)="md5.set($event)" />
    <og-radio-row class="r-a" title="Grupos" [selected]="format() === 'a'" (click)="format.set('a')" />
    <og-radio-row class="r-b" title="Em breve" [disabled]="true" [selected]="format() === 'b'" (click)="clicksOnDisabled.set(clicksOnDisabled() + 1)" />
  `,
})
class HostComponent {
  readonly gender = signal('Masculino');
  readonly spots = signal(16);
  readonly stepperOff = signal(false);
  readonly md5 = signal(false);
  readonly toggleOff = signal(false);
  readonly format = signal('');
  readonly clicksOnDisabled = signal(0);
}

describe('Controles do painel · teclado e ARIA', () => {
  let fixture: ComponentFixture<HostComponent>;
  const root = () => fixture.nativeElement as HTMLElement;
  const host = () => fixture.componentInstance;

  async function render(): Promise<void> {
    fixture.detectChanges();
    await fixture.whenStable();
  }

  function key(el: HTMLElement, k: 'Enter' | ' '): KeyboardEvent {
    const event = new KeyboardEvent('keydown', { key: k, bubbles: true, cancelable: true });
    el.dispatchEvent(event);
    return event;
  }

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [HostComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    fixture = TestBed.createComponent(HostComponent);
    await render();
  });

  describe('og-form-field', () => {
    it('liga o rótulo ao input projetado, gerando o id quando falta', () => {
      const [field] = [...root().querySelectorAll('og-form-field')];
      const label = field.querySelector('label')!;
      const input = field.querySelector('input')!;
      expect(input.id).not.toBe('');
      expect(label.htmlFor).toBe(input.id);
    });

    it('respeita o `for` explícito', () => {
      const field = root().querySelectorAll('og-form-field')[1];
      expect(field.querySelector('label')!.htmlFor).toBe('inicio-x');
    });
  });

  describe('og-select-chips', () => {
    it('chips são botões, o grupo se nomeia pelo rótulo do campo e o ativo é anunciado', () => {
      const group = root().querySelector<HTMLElement>('og-select-chips')!;
      const label = root().querySelectorAll('og-form-field')[2].querySelector('label')!;
      expect(group.getAttribute('role')).toBe('group');
      expect(group.getAttribute('aria-labelledby')).toBe(label.id);

      const chips = [...group.querySelectorAll<HTMLButtonElement>('.og-select-chip')];
      expect(chips.every((c) => c.tagName === 'BUTTON' && c.type === 'button')).toBeTrue();
      expect(chips.map((c) => c.getAttribute('aria-pressed'))).toEqual(['true', 'false']);
    });

    it('acionar um chip emite a opção', async () => {
      const chips = [...root().querySelectorAll<HTMLButtonElement>('.og-select-chip')];
      chips[1].click();
      await render();
      expect(host().gender()).toBe('Feminino');
      expect(chips[1].getAttribute('aria-pressed')).toBe('true');
    });
  });

  describe('og-stepper-static', () => {
    const buttons = () => [...root().querySelectorAll<HTMLButtonElement>('og-stepper-static .og-stepper-btn')];

    it('−/+ são botões nomeados e o valor é anunciado', () => {
      const [minus, plus] = buttons();
      expect(minus.tagName).toBe('BUTTON');
      expect(minus.getAttribute('aria-label')).toBe('Diminuir Vagas');
      expect(plus.getAttribute('aria-label')).toBe('Aumentar Vagas');
      expect(root().querySelector('og-stepper-static output')!.getAttribute('aria-live')).toBe('polite');
    });

    it('desabilitado, os botões saem do teclado e não emitem', async () => {
      host().stepperOff.set(true);
      await render();
      const [, plus] = buttons();
      expect(plus.disabled).toBeTrue();
      plus.click();
      await render();
      expect(host().spots()).toBe(16);
    });
  });

  describe('og-toggle-row', () => {
    const row = () => root().querySelector<HTMLElement>('og-toggle-row')!;

    it('é um switch focável, nomeado pelo título e descrito pela descrição', () => {
      expect(row().getAttribute('role')).toBe('switch');
      expect(row().getAttribute('tabindex')).toBe('0');
      expect(row().getAttribute('aria-checked')).toBe('false');
      expect(document.getElementById(row().getAttribute('aria-labelledby')!)!.textContent).toContain('Final em MD5');
      expect(document.getElementById(row().getAttribute('aria-describedby')!)!.textContent).toContain('Melhor de 5 sets.');
    });

    it('Espaço e Enter alternam sem rolar a página', async () => {
      const space = key(row(), ' ');
      await render();
      expect(space.defaultPrevented).toBeTrue();
      expect(host().md5()).toBeTrue();
      expect(row().getAttribute('aria-checked')).toBe('true');

      key(row(), 'Enter');
      await render();
      expect(host().md5()).toBeFalse();
    });

    it('desabilitado sai do Tab e o teclado não alterna', async () => {
      host().toggleOff.set(true);
      await render();
      expect(row().getAttribute('tabindex')).toBe('-1');
      key(row(), ' ');
      await render();
      expect(host().md5()).toBeFalse();
    });
  });

  describe('og-radio-row', () => {
    const radio = (cls: string) => root().querySelector<HTMLElement>(`og-radio-row.${cls}`)!;

    it('é um rádio focável com o estado marcado', async () => {
      expect(radio('r-a').getAttribute('role')).toBe('radio');
      expect(radio('r-a').getAttribute('tabindex')).toBe('0');
      expect(radio('r-a').getAttribute('aria-checked')).toBe('false');
      key(radio('r-a'), ' ');
      await render();
      expect(host().format()).toBe('a');
      expect(radio('r-a').getAttribute('aria-checked')).toBe('true');
    });

    it('indisponível fica marcado como tal e o teclado não dispara o clique do pai', async () => {
      expect(radio('r-b').getAttribute('aria-disabled')).toBe('true');
      key(radio('r-b'), 'Enter');
      await render();
      expect(host().clicksOnDisabled()).toBe(0);
    });
  });
});
