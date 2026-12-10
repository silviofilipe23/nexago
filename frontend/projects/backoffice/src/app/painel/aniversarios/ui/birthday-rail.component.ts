import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { IconComponent } from '../../ui/icon.component';
import { PanelCardComponent } from '../../ui/panel-card.component';
import { PillComponent, type PillTone } from '../../ui/pill.component';
import {
  STATUS_LABELS,
  brl,
  budgetBar,
  dayLabel,
  giftLabel,
  previewText,
  reasonLabel,
  type BirthdayGiftConfig,
  type BirthdayOverview,
  type OverviewRow,
  type RowStatus,
} from '../data/birthday-gifts';

const TONES: Record<RowStatus, PillTone> = {
  sent: 'green',
  greeting: 'green',
  held: 'yellow',
  scheduled: 'orange',
  out: 'dim',
};

/** Coluna da direita: prévia para o atleta, custo do mês, próximos 7 dias, sem data. */
@Component({
  selector: 'bo-birthday-rail',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PanelCardComponent, PillComponent, IconComponent],
  template: `
    <bo-panel-card kicker="Prévia" title="O que o atleta recebe">
      <div class="push">
        <span class="app">nexaGO · agora</span>
        <strong>{{ preview().title }}</strong>
        <span>{{ preview().body }}</span>
      </div>
      @if (config().gift.type === 'store_coupon') {
        <div class="gift">
          <span class="big">{{ config().gift.percent }}% off</span>
          <span class="code">NIVER••••••</span>
          <span class="fine">{{ giftText() }} · código pessoal · um uso</span>
        </div>
      }
    </bo-panel-card>

    <bo-panel-card kicker="Custo do mês" [title]="spentLabel()">
      @if (overview().budget.capCents) {
        <div class="bar" role="img" [attr.aria-label]="barLabel()">
          <span class="forecast" [style.width.%]="bar().forecastPct"></span>
          <span class="spent" [style.width.%]="bar().spentPct"></span>
        </div>
        <p class="fine">
          Teto {{ money(overview().budget.capCents ?? 0) }}
          @if (overview().budget.forecastCents !== null) {
            · previsão {{ money(overview().budget.forecastCents ?? 0) }}
          }
        </p>
      } @else {
        <p class="fine">Sem teto: tudo o que for usado entra.</p>
      }
      <p class="fine">Conta o desconto dos pedidos pagos com os cupons de aniversário.</p>
    </bo-panel-card>

    <bo-panel-card kicker="Próximos 7 dias" [title]="weekTitle()">
      @if (overview().upcoming.length === 0) {
        <p class="fine">Ninguém faz aniversário nos próximos 7 dias.</p>
      } @else {
        <ul class="list">
          @for (r of overview().upcoming; track r.uid + r.dateKey) {
            <li>
              <div class="who">
                <strong>{{ r.name }}</strong>
                <span class="fine">{{ when(r) }}{{ r.age ? ' · ' + r.age + ' anos' : '' }}</span>
                @if (r.reason) {
                  <span class="fine">{{ reason(r) }}</span>
                }
              </div>
              @if (r.status === 'held' && r.grantId) {
                <button type="button" class="bo-mini-btn" [disabled]="busy()" (click)="release.emit(r.grantId)">Liberar</button>
              } @else {
                <bo-pill [tone]="tone(r)">{{ label(r) }}</bo-pill>
              }
            </li>
          }
        </ul>
      }
    </bo-panel-card>

    @if (olderHeld().length > 0) {
      <bo-panel-card kicker="Para revisar" title="Segurados este mês">
        <ul class="list">
          @for (r of olderHeld(); track r.grantId) {
            <li>
              <div class="who">
                <strong>{{ r.name }}</strong>
                <span class="fine">{{ when(r) }} · {{ reason(r) }}</span>
              </div>
              <button type="button" class="bo-mini-btn" [disabled]="busy()" (click)="release.emit(r.grantId!)">Liberar</button>
            </li>
          }
        </ul>
      </bo-panel-card>
    }

    <bo-panel-card kicker="Sem data de nascimento" [title]="missingTitle()">
      <p class="fine">Quem não informou a data não recebe nada. Um aviso pede para completar o perfil.</p>
      <button
        type="button"
        class="bo-mini-btn"
        [disabled]="busy() || overview().missingBirthDate === 0"
        (click)="notifyMissing.emit()"
      >
        <bo-icon name="bell" [size]="13" />
        Avisar os {{ overview().missingBirthDate }}
      </button>
    </bo-panel-card>
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 16px; min-width: 0; }
    .push { display: flex; flex-direction: column; gap: 4px; padding: 12px 14px; border-radius: var(--nx-r-3, 14px); background: var(--nx-surface-1); font-size: 13px; color: var(--nx-text-mute); line-height: 1.35; }
    .push strong { color: var(--nx-text); font-size: 13.5px; }
    .app { font-family: var(--nx-font-mono); font-size: 10px; letter-spacing: 0.08em; text-transform: uppercase; color: var(--nx-text-dim); }
    .gift { margin-top: 12px; display: flex; flex-direction: column; gap: 6px; padding: 14px; border-radius: var(--nx-r-3, 14px); background: linear-gradient(135deg, var(--nx-orange-500), #7a2a05); color: #fff; }
    .big { font-family: var(--nx-font-display); font-weight: 800; font-size: 26px; letter-spacing: -0.02em; }
    .code { font-family: var(--nx-font-mono); font-size: 14px; letter-spacing: 0.12em; }
    .gift .fine { color: rgba(255, 255, 255, 0.8); }
    .fine { margin: 6px 0 0; font-size: 12px; color: var(--nx-text-dim); display: block; }
    .bar { position: relative; height: 10px; border-radius: 999px; background: var(--nx-surface-1); overflow: hidden; }
    .bar span { position: absolute; left: 0; top: 0; bottom: 0; border-radius: 999px; }
    .forecast { background: rgba(255, 120, 40, 0.3); }
    .spent { background: var(--nx-orange-500); }
    .list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; }
    .list li { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 10px 0; border-top: 1px solid var(--nx-line); }
    .list li:first-child { border-top: 0; }
    .who { display: flex; flex-direction: column; min-width: 0; }
    .who strong { font-size: 13px; color: var(--nx-text); }
    .who .fine { margin: 2px 0 0; }
    .bo-mini-btn { display: inline-flex; align-items: center; gap: 6px; margin-top: 10px; }
    .list .bo-mini-btn { margin-top: 0; }
  `,
})
export class BirthdayRailComponent {
  readonly overview = input.required<BirthdayOverview>();
  readonly config = input.required<BirthdayGiftConfig>();
  readonly firstName = input('Marina');
  readonly busy = input(false);
  readonly release = output<string>();
  readonly notifyMissing = output<void>();

  protected readonly preview = computed(() => previewText(this.config(), this.firstName(), this.overview().today));
  protected readonly giftText = computed(() => giftLabel(this.config()));
  protected readonly bar = computed(() => budgetBar(this.overview().budget));
  protected readonly spentLabel = computed(() => `${brl(this.overview().budget.spentCents)} usados`);
  protected readonly barLabel = computed(() => `Usado ${this.bar().spentPct}% do teto, previsão ${this.bar().forecastPct}%`);
  protected readonly weekTitle = computed(() => {
    const n = this.overview().kpis.birthdaysWeek;
    return n === 1 ? '1 aniversariante' : `${n} aniversariantes`;
  });
  protected readonly missingTitle = computed(() => {
    const n = this.overview().missingBirthDate;
    return n === 1 ? '1 atleta' : `${n} atletas`;
  });
  /** Segurados do mês que já saíram da janela dos próximos 7 dias. */
  protected readonly olderHeld = computed(() => {
    const shown = new Set(this.overview().upcoming.map((r) => r.grantId).filter((id) => id !== null));
    return this.overview().held.filter((r) => r.grantId !== null && !shown.has(r.grantId));
  });

  protected money(cents: number): string {
    return brl(cents);
  }

  protected when(r: OverviewRow): string {
    return dayLabel(r.dateKey, this.overview().today);
  }

  protected reason(r: OverviewRow): string {
    return reasonLabel(r.reason);
  }

  protected tone(r: OverviewRow): PillTone {
    return TONES[r.status];
  }

  protected label(r: OverviewRow): string {
    return STATUS_LABELS[r.status];
  }
}
