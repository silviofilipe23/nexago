import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { ConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { IconComponent } from '../ui/icon.component';
import { KpiCardComponent } from '../ui/kpi-card.component';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PillComponent } from '../ui/pill.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import {
  birthdayErrorMessage,
  brl,
  configProblems,
  rate,
  sameConfig,
  type BirthdayGiftConfig,
  type BirthdayOverview,
} from './data/birthday-gifts';
import { BirthdayGiftsRepository } from './data/birthday-gifts.repository';
import { BirthdayRailComponent } from './ui/birthday-rail.component';
import { BirthdayRuleEditorComponent } from './ui/birthday-rule-editor.component';

type LoadState = 'loading' | 'ok' | 'error';
type Confirm = 'enable' | 'pause' | 'notify' | null;

/**
 * Brindes de aniversário (Modelo A, piloto automático): uma regra só, salva aqui, que a
 * agendada das 09:00 aplica todo dia. Spec: docs/superpowers/specs/2026-12-10-brindes-de-aniversario-design.md.
 */
@Component({
  selector: 'bo-panel-aniversarios',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    PanelShellComponent,
    PageHeaderComponent,
    KpiCardComponent,
    IconComponent,
    PillComponent,
    ConfirmDialogComponent,
    BirthdayRuleEditorComponent,
    BirthdayRailComponent,
  ],
  template: `
    <bo-panel-shell>
      <bo-page-header title="Aniversários" subtitle="Engajamento › Brindes de aniversário">
        @if (draft(); as d) {
          <div class="actions">
            <bo-pill [tone]="saved()?.enabled ? 'green' : 'dim'">
              {{ saved()?.enabled ? 'Automático ligado' : 'Automático desligado' }}
            </bo-pill>
            <button type="button" class="bo-mini-btn" [disabled]="busy()" (click)="confirm.set(saved()?.enabled ? 'pause' : 'enable')">
              {{ saved()?.enabled ? 'Pausar envios' : 'Ligar envios' }}
            </button>
            <button type="button" class="bo-mini-btn" [disabled]="busy() || problems().length > 0" (click)="sendTest()">
              <bo-icon name="bell" [size]="13" />
              Enviar teste para mim
            </button>
            <button
              type="button"
              class="bo-mini-btn bo-mini-btn-primary"
              [disabled]="busy() || !dirty() || problems().length > 0"
              (click)="save(d)"
            >
              Salvar regra
            </button>
          </div>
        }
      </bo-page-header>

      <div class="body">
        @if (notice()) {
          <div class="bo-feedback" role="status">{{ notice() }}</div>
        }
        @if (actionError()) {
          <div class="bo-alert" role="alert">
            <bo-icon name="alert" [size]="16" />
            <span>{{ actionError() }}</span>
          </div>
        }

        @switch (state()) {
          @case ('loading') {
            <div class="skeleton"></div>
          }
          @case ('error') {
            <div class="bo-alert" role="alert">
              <bo-icon name="alert" [size]="16" />
              <span>{{ loadError() }}</span>
            </div>
            <button type="button" class="bo-mini-btn retry" (click)="load()">Tentar de novo</button>
          }
          @default {
            @if (overview(); as o) {
              <div class="kpis">
                <bo-kpi-card label="Aniversariantes do mês" [value]="'' + o.kpis.birthdaysMonth" [note]="o.kpis.birthdaysToday + ' hoje'" />
                <bo-kpi-card label="Presentes enviados" [value]="'' + o.kpis.sent" [note]="'no mês de ' + monthName()" />
                <bo-kpi-card label="Abertos" [value]="'' + o.kpis.opened" [note]="rate(o.kpis.opened, o.kpis.sent) + ' dos enviados'" />
                <bo-kpi-card label="Resgatados" [value]="'' + o.kpis.redeemed" [note]="rate(o.kpis.redeemed, o.kpis.sent) + ' usaram o cupom'" />
                <bo-kpi-card label="Custo do mês" [value]="money(o.budget.spentCents)" [note]="capNote()" />
              </div>

              @if (dirty()) {
                <p class="dirty"><bo-icon name="edit" [size]="13" /> Alterações não salvas</p>
              }

              <div class="columns">
                @if (draft(); as d) {
                  <bo-birthday-rule-editor
                    [config]="d"
                    [problems]="problems()"
                    [disabled]="busy()"
                    [eligibleMonth]="o.audience.monthEligible"
                    [celebrantsMonth]="o.audience.monthCelebrants"
                    (configChange)="draft.set($event)"
                  />
                  <bo-birthday-rail
                    [overview]="o"
                    [config]="d"
                    [busy]="busy()"
                    (release)="release($event)"
                    (notifyMissing)="confirm.set('notify')"
                  />
                }
              </div>
              <p class="note">
                <bo-icon name="clock" [size]="14" />
                Os números contam a regra salva. Atualizado às {{ time(o.generatedAtMs) }}.
              </p>
            }
          }
        }
      </div>

      <bo-confirm-dialog
        [open]="confirm() !== null"
        [title]="confirmTitle()"
        [description]="confirmText()"
        [confirmLabel]="confirmLabel()"
        [tone]="confirm() === 'pause' ? 'danger' : 'primary'"
        [busy]="busy()"
        (confirmed)="onConfirm()"
        (dismissed)="confirm.set(null)"
      />
    </bo-panel-shell>
  `,
  styles: `
    .body { padding: 24px 32px 40px; display: flex; flex-direction: column; gap: 16px; min-width: 0; }
    @media (max-width: 760px) { .body { padding: 16px; } }
    .kpis { display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); gap: 12px; }
    @media (max-width: 1100px) {
      .kpis { grid-template-columns: repeat(2, minmax(0, 1fr)); }
      .kpis > :last-child { grid-column: 1 / -1; }
    }
    .columns { display: grid; grid-template-columns: minmax(0, 1fr) 360px; gap: 16px; align-items: start; }
    @media (max-width: 1100px) { .columns { grid-template-columns: 1fr; } }
    .dirty { display: inline-flex; align-items: center; gap: 6px; margin: 0; font-size: 12.5px; color: var(--nx-orange-400); }
    .note { display: flex; align-items: center; gap: 10px; margin: 0; font-size: 12.5px; color: var(--nx-text-dim); }
    .skeleton { height: 320px; border-radius: var(--nx-r-3); background: var(--nx-surface-1); opacity: 0.6; }
    .retry { align-self: flex-start; }
    .actions { flex: 1000 1 0; min-width: 0; display: flex; flex-wrap: wrap; justify-content: flex-end; align-items: center; gap: 8px; }
    .actions > * { flex: none; }
    .bo-mini-btn { display: inline-flex; align-items: center; gap: 6px; white-space: nowrap; }
  `,
})
export class PanelAniversariosComponent {
  private readonly repository = inject(BirthdayGiftsRepository);

  protected readonly state = signal<LoadState>('loading');
  protected readonly loadError = signal('');
  protected readonly actionError = signal('');
  protected readonly notice = signal('');
  protected readonly busy = signal(false);
  protected readonly overview = signal<BirthdayOverview | null>(null);
  /** O que está gravado; `draft` é o que está na tela. */
  protected readonly saved = signal<BirthdayGiftConfig | null>(null);
  protected readonly draft = signal<BirthdayGiftConfig | null>(null);
  protected readonly confirm = signal<Confirm>(null);

  protected readonly problems = computed(() => {
    const d = this.draft();
    return d ? configProblems(d) : [];
  });
  protected readonly dirty = computed(() => {
    const d = this.draft();
    const s = this.saved();
    return d !== null && s !== null && !sameConfig(d, s);
  });
  protected readonly monthName = computed(() => {
    const month = this.overview()?.month ?? '';
    const ms = Date.parse(`${month}-15T12:00:00Z`);
    return Number.isFinite(ms) ? new Date(ms).toLocaleDateString('pt-BR', { month: 'long', timeZone: 'UTC' }) : '';
  });
  protected readonly capNote = computed(() => {
    const cap = this.overview()?.budget.capCents ?? null;
    return cap === null ? 'sem teto' : `teto ${brl(cap)}`;
  });
  protected readonly confirmTitle = computed(() => {
    switch (this.confirm()) {
      case 'enable':
        return 'Ligar os presentes de aniversário?';
      case 'pause':
        return 'Pausar os envios?';
      case 'notify':
        return `Avisar ${this.overview()?.missingBirthDate ?? 0} atletas sem data de nascimento?`;
      default:
        return '';
    }
  });
  protected readonly confirmText = computed(() => {
    switch (this.confirm()) {
      case 'enable':
        return 'A partir de amanhã às 09:00, quem faz aniversário e se encaixa na regra recebe o presente e o push. A regra em edição é salva junto.';
      case 'pause':
        return 'Ninguém recebe presente enquanto estiver pausado. Os cupons já enviados continuam valendo.';
      case 'notify':
        return 'Vai um push pedindo para completar a data no perfil. Quem já recebeu esse aviso nos últimos 30 dias fica de fora.';
      default:
        return '';
    }
  });
  protected readonly confirmLabel = computed(() =>
    this.confirm() === 'enable' ? 'Ligar' : this.confirm() === 'pause' ? 'Pausar' : 'Avisar',
  );

  constructor() {
    void this.load();
  }

  async load(): Promise<void> {
    this.state.set('loading');
    try {
      const o = await this.repository.overview();
      this.overview.set(o);
      this.saved.set(o.config);
      this.draft.set(o.config);
      this.state.set('ok');
    } catch (error) {
      this.loadError.set(`Não foi possível carregar os aniversários. ${birthdayErrorMessage(error)}`);
      this.state.set('error');
    }
  }

  protected async save(config: BirthdayGiftConfig): Promise<void> {
    await this.run(async () => {
      const version = await this.repository.save(config, this.overview()?.version ?? 0);
      this.saved.set(config);
      this.overview.update((o) => (o ? { ...o, config, version } : o));
      this.notice.set('Regra salva. Vale a partir do próximo envio das 09:00.');
      await this.refresh();
    });
  }

  protected async onConfirm(): Promise<void> {
    const kind = this.confirm();
    const d = this.draft();
    if (!kind || !d) return;
    if (kind === 'notify') {
      await this.run(async () => {
        const r = await this.repository.notifyMissingBirthDate();
        this.notice.set(`Aviso enviado a ${r.notified} atletas${r.skipped ? ` (${r.skipped} já tinham sido avisados)` : ''}.`);
      });
    } else {
      const next = { ...d, enabled: kind === 'enable' };
      this.draft.set(next);
      await this.save(next);
    }
    this.confirm.set(null);
  }

  protected async sendTest(): Promise<void> {
    const d = this.draft();
    if (!d) return;
    await this.run(async () => {
      const sent = await this.repository.sendTest(d);
      this.notice.set(
        sent > 0
          ? 'Teste enviado para o seu celular (só para você, sem cupom de verdade).'
          : 'Teste gravado no seu sino, mas nenhum aparelho seu recebeu o push.',
      );
    });
  }

  protected async release(grantId: string): Promise<void> {
    await this.run(async () => {
      await this.repository.release(grantId);
      this.notice.set('Presente liberado e avisado ao atleta.');
      await this.refresh();
    });
  }

  protected rate(part: number, total: number): string {
    return rate(part, total);
  }

  protected money(cents: number): string {
    return brl(cents);
  }

  protected time(ms: number): string {
    return new Date(ms).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' });
  }

  /** Recarrega os números sem perder a edição em curso. */
  private async refresh(): Promise<void> {
    const o = await this.repository.overview();
    this.overview.set(o);
    this.saved.set(o.config);
  }

  private async run(action: () => Promise<void>): Promise<void> {
    this.busy.set(true);
    this.notice.set('');
    this.actionError.set('');
    try {
      await action();
    } catch (error) {
      this.actionError.set(birthdayErrorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}
