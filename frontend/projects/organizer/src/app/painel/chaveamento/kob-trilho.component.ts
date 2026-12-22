import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { RouterLink } from '@angular/router';
import { OgIconComponent } from '../ui/icon.component';
import type { KobFooter, KobFooterAction, KobFooterSecondary, KobTrailPhase } from './kob-fases-trilho';
import { KOB_BUTTON_STYLES, KOB_CARD_STYLES } from './kob-fases.styles';

/** O caminho da categoria em fases e, embaixo, a próxima ação do organizador. */
@Component({
  selector: 'og-kob-trilho',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgIconComponent],
  template: `
    <section class="card trail" [class.three]="phases().length > 2" [class.many]="phases().length > 3" aria-label="Fases da categoria">
      <ol>
        @for (phase of phases(); track phase.key; let last = $last) {
          <li [class.current]="phase.isCurrent" [class.waiting]="phase.status.tone === 'waiting'" [attr.aria-current]="phase.isCurrent ? 'step' : null">
            <div class="title">
              <h2>{{ phase.title }}</h2>
              <span class="pill" [class.win]="phase.status.tone === 'done'" [class.active]="phase.status.tone === 'active' || phase.status.tone === 'ready'">
                @if (phase.status.tone === 'done') {
                  <og-icon name="check" [size]="12" />
                }
                {{ phase.status.label }}
              </span>
            </div>
            <p class="count"><strong>{{ phase.number }}</strong> {{ phase.caption }}</p>
            <div class="dashes" aria-hidden="true">
              @for (dash of phase.dashes; track $index) {
                <i [class]="dash"></i>
              }
            </div>
            <p class="line">{{ phase.line }}</p>
          </li>
          @if (!last) {
            <li class="arrow" aria-hidden="true"><og-icon name="chevron" [size]="20" /></li>
          }
        }
      </ol>
      @if (footer(); as f) {
        <div class="footer" [class.warning]="f.isWarning">
          @if (f.isWarning) {
            <og-icon class="warning-icon" name="alert" [size]="18" />
          }
          <div class="footer-text">
            <p class="footer-title">{{ f.title }}</p>
            <p class="sub">{{ f.text }}</p>
          </div>
          <div class="footer-actions">
            @if (f.secondary; as extra) {
              @if (extra.action === 'redo_groups') {
                <a class="btn quiet" [routerLink]="groupsLink()"><og-icon [name]="extra.icon" [size]="16" />{{ extra.label }}</a>
              } @else {
                <button type="button" class="btn quiet" [attr.aria-disabled]="busyLabel() !== null ? true : null" (click)="busyLabel() === null && act.emit(extra.action)">
                  <og-icon [name]="extra.icon" [size]="16" />{{ extra.label }}
                </button>
              }
            }
            @if (f.action === 'open_games') {
              <a class="btn primary" [routerLink]="gamesLink()"><og-icon [name]="f.icon" [size]="16" />{{ f.label }}</a>
            } @else {
              <button type="button" class="btn" [class.primary]="f.action !== 'swap_partners'" [attr.aria-disabled]="busyLabel() !== null ? true : null" (click)="busyLabel() === null && act.emit(f.action)">
                <og-icon [name]="f.icon" [size]="16" />{{ busyLabel() ?? f.label }}
              </button>
            }
          </div>
        </div>
      }
    </section>
  `,
  styles: [
    KOB_CARD_STYLES,
    KOB_BUTTON_STYLES,
    `
      .trail { container-type: inline-size; border-radius: var(--nx-r-5); }
      ol { display: flex; flex-wrap: wrap; align-items: stretch; gap: 4px; padding: 10px; }
      li { flex: 1 1 200px; box-sizing: border-box; min-width: 0; padding: 18px clamp(14px, 2cqi, 20px); border: 1px solid transparent; border-radius: var(--nx-r-3); }
      li.current { background: var(--nx-surface-1); border-color: color-mix(in srgb, var(--nx-orange-500) 50%, transparent); }
      li.arrow { flex: none; display: grid; place-items: center; padding: 0; color: var(--nx-text-dim); }
      .title { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 6px 10px; }
      h2 { font-weight: 600; font-size: 15px; }
      .count { display: flex; flex-wrap: wrap; align-items: baseline; gap: 2px 9px; margin: 12px 0 0; font-family: var(--nx-font-ui); font-size: 13px; color: var(--nx-text-mute); }
      .count strong { font-family: var(--nx-font-mono); font-weight: 600; font-size: 34px; line-height: 1.1; letter-spacing: -0.03em; color: var(--nx-text); }
      .waiting h2, .waiting .count strong { color: var(--nx-text-mute); }
      .dashes { display: flex; gap: 4px; margin-top: 14px; }
      .dashes i { flex: 1 1 0; max-width: 34px; height: 5px; border-radius: 3px; background: var(--nx-line-strong); }
      .dashes i.done { background: var(--nx-text); }
      .dashes i.live { background: var(--nx-live); }
      .line { margin: 9px 0 0; font-family: var(--nx-font-ui); font-size: 12.5px; line-height: 1.4; color: var(--nx-text-mute); }
      .footer { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px 20px; padding: 14px 20px 14px 30px; border-top: 1px solid var(--nx-line); }
      .footer.warning { border-top-color: color-mix(in srgb, var(--nx-pending) 40%, transparent); }
      .warning-icon { color: var(--nx-pending); }
      .btn.quiet { border-color: transparent; background: transparent; color: var(--nx-text-mute); }
      .btn.quiet:hover { background: var(--nx-surface-1); color: var(--nx-text); }
      .footer-actions { display: flex; flex-wrap: wrap; align-items: center; justify-content: flex-end; gap: 10px; margin-left: auto; }
      .footer-text { flex: 1 1 280px; min-width: 0; }
      .footer-title { margin: 0; font-family: var(--nx-font-display); font-weight: 600; font-size: 14.5px; line-height: 1.4; color: var(--nx-text); }
      /* Três fases apertadas: o selo desce em todas, para os números continuarem no mesmo prumo. */
      @container (max-width: 900px) { .three .title { flex-direction: column; align-items: flex-start; } .three .count { flex-wrap: nowrap; } }
      /* Sem largura para as fases lado a lado, a seta apontaria para o vazio. */
      @container (max-width: 690px) { li.arrow { display: none; } }
      .many li:not(.arrow) { flex-basis: 170px; }
      @container (max-width: 1100px) { .many li.arrow { display: none; } .many .title { flex-direction: column; align-items: flex-start; } }
      @media (max-width: 760px) { .footer { padding-left: 20px; } .footer-actions, .footer .btn { flex: 1 1 100%; } }
    `,
  ],
})
export class KobTrilhoComponent {
  readonly phases = input.required<readonly KobTrailPhase[]>();
  readonly footer = input<KobFooter | null>(null);
  readonly gamesLink = input.required<readonly string[]>();
  /** Tela Gerar grupos da categoria. */
  readonly groupsLink = input.required<readonly string[]>();
  /** Texto do botão enquanto a ação roda; `null` = livre. */
  readonly busyLabel = input<string | null>(null);
  readonly act = output<KobFooterAction | KobFooterSecondary['action']>();
}
