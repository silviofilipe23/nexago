import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { FieldComponent } from '../../ui/field.component';
import { PanelCardComponent } from '../../ui/panel-card.component';
import { PillComponent } from '../../ui/pill.component';
import { ToggleComponent } from '../../ui/toggle.component';
import {
  PERCENT_MAX,
  PERCENT_MIN,
  TITLE_MAX,
  VALIDITY_OPTIONS,
  centsFromReais,
  daysFromText,
  reaisFromCents,
  type BirthdayGiftConfig,
  type CapAction,
  type ValidityDays,
} from '../data/birthday-gifts';

/** Brindes que o desenho prevê e ainda não existem de ponta a ponta. */
const SOON_GIFTS = ['Crédito nexaGO', 'Brinde físico', 'Parceiro do Clube', 'Hora de quadra'];

/** As 4 seções da regra (quem recebe, o que ganha, quando avisa, limites). Só apresenta. */
@Component({
  selector: 'bo-birthday-rule-editor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PanelCardComponent, FieldComponent, ToggleComponent, PillComponent],
  template: `
    <bo-panel-card kicker="1" title="Quem recebe">
      <div class="chips">
        <span class="bo-chip active fixed">Cadastro completo</span>
        <span class="bo-chip active fixed">Atleta ativo</span>
      </div>
      <div class="grid">
        <bo-field label="Abriu o app nos últimos (dias)" hint="Vazio = qualquer um">
          <input
            class="bo-input"
            inputmode="numeric"
            [class.invalid]="invalid('audience.activeWithinDays')"
            [value]="days(config().audience.activeWithinDays)"
            [disabled]="disabled()"
            (input)="patchAudience({ activeWithinDays: daysOf($event) })"
          />
        </bo-field>
        <bo-field label="Conta com pelo menos (dias)" hint="Evita conta criada só pelo presente">
          <input
            class="bo-input"
            inputmode="numeric"
            [class.invalid]="invalid('audience.minAccountAgeDays')"
            [value]="days(config().audience.minAccountAgeDays)"
            [disabled]="disabled()"
            (input)="patchAudience({ minAccountAgeDays: daysOf($event) })"
          />
        </bo-field>
      </div>
      <div class="row">
        <div>
          <strong>Só quem tem o app instalado</strong>
          <span class="hint">O presente chega por push e a tela é no app</span>
        </div>
        <bo-toggle
          ariaLabel="Só quem tem o app instalado"
          [checked]="config().audience.requireApp"
          [disabled]="disabled()"
          (checkedChange)="patchAudience({ requireApp: $event })"
        />
      </div>
      <p class="count">
        <strong>{{ eligibleMonth() }}</strong> de {{ celebrantsMonth() }} aniversariantes deste mês se encaixam na regra
      </p>
    </bo-panel-card>

    <bo-panel-card kicker="2" title="O que ganha">
      <div class="chips" role="radiogroup" aria-label="Tipo de brinde">
        <button
          type="button"
          role="radio"
          class="bo-chip"
          [class.active]="config().gift.type === 'store_coupon'"
          [attr.aria-checked]="config().gift.type === 'store_coupon'"
          [disabled]="disabled()"
          (click)="patchGift({ type: 'store_coupon' })"
        >
          Cupom da Loja
        </button>
        <button
          type="button"
          role="radio"
          class="bo-chip"
          [class.active]="config().gift.type === 'none'"
          [attr.aria-checked]="config().gift.type === 'none'"
          [disabled]="disabled()"
          (click)="patchGift({ type: 'none' })"
        >
          Só os parabéns
        </button>
        @for (soon of soonGifts; track soon) {
          <span class="bo-chip soon">{{ soon }} <bo-pill tone="dim">em breve</bo-pill></span>
        }
      </div>
      @if (config().gift.type === 'store_coupon') {
        <div class="grid three">
          <bo-field label="Desconto (%)" [hint]="'De ' + percentMin + ' a ' + percentMax + '%, na loja inteira'">
            <input
              class="bo-input"
              inputmode="numeric"
              [class.invalid]="invalid('gift.percent')"
              [value]="config().gift.percent"
              [disabled]="disabled()"
              (input)="patchGift({ percent: numberOf($event) })"
            />
          </bo-field>
          <bo-field label="Pedido mínimo (R$)" hint="Vazio = sem mínimo">
            <input
              class="bo-input"
              inputmode="numeric"
              [class.invalid]="invalid('gift.minOrderCents')"
              [value]="reais(config().gift.minOrderCents)"
              [disabled]="disabled()"
              (input)="patchGift({ minOrderCents: centsOf($event) })"
            />
          </bo-field>
          <bo-field label="Validade" hint="Conta a partir do dia do aniversário">
            <select class="bo-select" [disabled]="disabled()" (change)="patchGift({ validityDays: validityOf($event) })">
              @for (d of validityOptions; track d) {
                <option [value]="d" [selected]="config().gift.validityDays === d">{{ d }} dias</option>
              }
            </select>
          </bo-field>
        </div>
        <p class="hint">Código pessoal (NIVER…), um uso, só a conta do aniversariante consegue usar.</p>
      }
    </bo-panel-card>

    <bo-panel-card kicker="3" title="Quando e como avisa">
      <div class="row">
        <div>
          <strong>No dia, às 09:00</strong>
          <span class="hint">Push e card na Início do app (e no sino)</span>
        </div>
        <bo-pill tone="green">sempre</bo-pill>
      </div>
      <div class="row">
        <div>
          <strong>Lembrete 3 dias antes de vencer</strong>
          <span class="hint">Só para quem ainda não usou o cupom</span>
        </div>
        <bo-toggle
          ariaLabel="Lembrete 3 dias antes de vencer"
          [checked]="config().reminder"
          [disabled]="disabled()"
          (checkedChange)="patch({ reminder: $event })"
        />
      </div>
      <div class="row soon-row">
        <span>Aviso 7 dias antes · E-mail · WhatsApp</span>
        <bo-pill tone="dim">em breve</bo-pill>
      </div>
      <bo-field label="Título" [hint]="'Até ' + titleMax + ' caracteres · use [primeiro nome]'">
        <input
          class="bo-input"
          [class.invalid]="invalid('message.title')"
          [value]="config().message.title"
          [disabled]="disabled()"
          (input)="patchMessage({ title: text($event) })"
        />
      </bo-field>
      <bo-field label="Texto com brinde" hint="Marcadores: [primeiro nome], [brinde], [validade]">
        <textarea
          class="bo-input area"
          rows="2"
          [class.invalid]="invalid('message.body')"
          [value]="config().message.body"
          [disabled]="disabled()"
          (input)="patchMessage({ body: text($event) })"
        ></textarea>
      </bo-field>
      <bo-field label="Texto só de parabéns" hint="Quando o teto acaba ou o brinde é só os parabéns">
        <textarea
          class="bo-input area"
          rows="2"
          [class.invalid]="invalid('message.greetingBody')"
          [value]="config().message.greetingBody"
          [disabled]="disabled()"
          (input)="patchMessage({ greetingBody: text($event) })"
        ></textarea>
      </bo-field>
    </bo-panel-card>

    <bo-panel-card kicker="4" title="Limites e segurança">
      <div class="grid">
        <bo-field label="Teto do mês (R$)" hint="Soma dos descontos usados no mês · vazio = sem teto">
          <input
            class="bo-input"
            inputmode="numeric"
            [class.invalid]="invalid('budget.monthlyCapCents')"
            [value]="reais(config().budget.monthlyCapCents)"
            [disabled]="disabled()"
            (input)="patchBudget({ monthlyCapCents: centsOf($event) })"
          />
        </bo-field>
        <bo-field label="Ao bater o teto">
          <select class="bo-select" [disabled]="disabled()" (change)="patchBudget({ onCap: capOf($event) })">
            <option value="greeting" [selected]="config().budget.onCap === 'greeting'">Mandar só os parabéns</option>
            <option value="hold" [selected]="config().budget.onCap === 'hold'">Segurar para eu liberar</option>
          </select>
        </bo-field>
      </div>
      <ul class="locks">
        <li>Um presente por atleta a cada ano</li>
        <li>Mudou a data de nascimento há menos de 30 dias: fica para revisar</li>
        <li>Contas repetidas da mesma pessoa (mesmo WhatsApp): só uma recebe</li>
        <li>Quem nasceu em 29/02 comemora em 28/02 nos anos comuns</li>
      </ul>
    </bo-panel-card>
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 16px; min-width: 0; }
    .chips { display: flex; flex-wrap: wrap; gap: 8px; margin-bottom: 14px; }
    .fixed { cursor: default; display: inline-flex; align-items: center; }
    .soon { opacity: 0.55; cursor: not-allowed; display: inline-flex; align-items: center; gap: 6px; }
    .grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 12px; margin-bottom: 12px; }
    .grid.three { grid-template-columns: repeat(3, minmax(0, 1fr)); }
    @media (max-width: 760px) { .grid, .grid.three { grid-template-columns: 1fr; } }
    .row { display: flex; align-items: center; justify-content: space-between; gap: 16px; padding: 10px 0; border-top: 1px solid var(--nx-line); }
    .row strong { display: block; font-size: 13px; color: var(--nx-text); }
    .hint { display: block; font-size: 12px; color: var(--nx-text-dim); margin: 2px 0 0; }
    .soon-row { color: var(--nx-text-dim); font-size: 12.5px; margin-bottom: 8px; }
    .count { margin: 10px 0 0; font-size: 12.5px; color: var(--nx-text-mute); }
    .count strong { color: var(--nx-orange-400); font-family: var(--nx-font-mono); }
    .area { height: auto; min-height: 64px; padding: 10px 13px; resize: vertical; line-height: 1.4; }
    bo-field { display: block; margin-bottom: 10px; }
    .invalid { border-color: var(--nx-red-500, #ef4444); }
    .locks { margin: 6px 0 0; padding-left: 18px; display: flex; flex-direction: column; gap: 6px; font-size: 12.5px; color: var(--nx-text-mute); }
  `,
})
export class BirthdayRuleEditorComponent {
  readonly config = input.required<BirthdayGiftConfig>();
  readonly problems = input<readonly string[]>([]);
  readonly disabled = input(false);
  readonly eligibleMonth = input(0);
  readonly celebrantsMonth = input(0);
  readonly configChange = output<BirthdayGiftConfig>();

  protected readonly soonGifts = SOON_GIFTS;
  protected readonly validityOptions = VALIDITY_OPTIONS;
  protected readonly percentMin = PERCENT_MIN;
  protected readonly percentMax = PERCENT_MAX;
  protected readonly titleMax = TITLE_MAX;

  protected invalid(field: string): boolean {
    return this.problems().includes(field);
  }

  protected patch(p: Partial<BirthdayGiftConfig>): void {
    this.configChange.emit({ ...this.config(), ...p });
  }

  protected patchAudience(p: Partial<BirthdayGiftConfig['audience']>): void {
    this.patch({ audience: { ...this.config().audience, ...p } });
  }

  protected patchGift(p: Partial<BirthdayGiftConfig['gift']>): void {
    this.patch({ gift: { ...this.config().gift, ...p } });
  }

  protected patchMessage(p: Partial<BirthdayGiftConfig['message']>): void {
    this.patch({ message: { ...this.config().message, ...p } });
  }

  protected patchBudget(p: Partial<BirthdayGiftConfig['budget']>): void {
    this.patch({ budget: { ...this.config().budget, ...p } });
  }

  protected days(v: number | null): string {
    return v === null ? '' : String(v);
  }

  protected reais(v: number | null): string {
    return reaisFromCents(v);
  }

  protected text(e: Event): string {
    return (e.target as HTMLInputElement).value;
  }

  protected daysOf(e: Event): number | null {
    return daysFromText(this.text(e));
  }

  protected numberOf(e: Event): number {
    const t = this.text(e).trim();
    return t === '' ? Number.NaN : Number(t);
  }

  protected centsOf(e: Event): number | null {
    return centsFromReais(this.text(e));
  }

  protected validityOf(e: Event): ValidityDays {
    return Number(this.text(e)) as ValidityDays;
  }

  protected capOf(e: Event): CapAction {
    return this.text(e) === 'hold' ? 'hold' : 'greeting';
  }
}
