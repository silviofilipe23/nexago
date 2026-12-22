import { ChangeDetectionStrategy, Component, computed, input, signal } from '@angular/core';
import type { KobGroup } from '@nexago/king-of-beach';
import { joinNames } from '../chaveamento/kob-fases-format';
import { kobRoundsPreview } from '../data/kob-generation';
import { kobWords, type KobWordGender } from '../data/kob-words';

/** O rodízio de cada grupo, rodada a rodada, antes de publicar. */
@Component({
  selector: 'og-kob-rodadas-previa',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="og-krp">
      <header>
        <div>
          <h2>Prévia das rodadas</h2>
          <p>{{ subtitle() }}</p>
        </div>
        <div class="og-krp-tabs" role="group" aria-label="Grupo da prévia">
          @for (g of groups(); track g.id) {
            <button type="button" [class.active]="g.id === current()?.id" [attr.aria-pressed]="g.id === current()?.id" (click)="viewId.set(g.id)">
              Grupo {{ g.id }}
            </button>
          }
        </div>
      </header>
      @if (rounds().length > 0) {
        <ol>
          @for (r of rounds(); track $index) {
            <li>
              <span class="og-krp-round">Rodada {{ r.round }}</span>
              <span class="og-krp-game">{{ r.sideA }}<span class="og-krp-x"> × </span>{{ r.sideB }}</span>
              <span class="og-krp-off">{{ r.sitsOut.length > 0 ? 'folga: ' + joinNames(r.sitsOut) : 'ninguém folga' }}</span>
            </li>
          }
        </ol>
      }
    </section>
  `,
  styles: `
    :host {
      display: block;
      min-width: 0;
    }
    .og-krp {
      overflow: hidden;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      background: var(--nx-surface-0);
    }
    header {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 18px 20px;
    }
    h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-size: 17px;
      font-weight: 700;
      line-height: 1.3;
      letter-spacing: -0.01em;
    }
    p {
      margin: 2px 0 0;
      font-size: 13px;
      line-height: 1.5;
      color: var(--nx-text-mute);
    }
    .og-krp-tabs {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
    }
    .og-krp-tabs button {
      min-height: 40px;
      padding: 0 16px;
      border: 1px solid var(--nx-line-strong);
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
      color: var(--nx-text-mute);
      font-family: var(--nx-font-display);
      font-size: 13px;
      font-weight: 600;
      cursor: pointer;
    }
    .og-krp-tabs button.active {
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-tint);
      color: var(--nx-orange-400);
    }
    ol {
      margin: 0;
      padding: 0 0 8px;
      list-style: none;
    }
    li {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 4px 14px;
      min-height: 46px;
      padding: 6px 20px;
      border-top: 1px solid var(--nx-line);
    }
    .og-krp-round {
      flex: none;
      width: 72px;
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
    .og-krp-game {
      flex: 1 1 240px;
      min-width: 0;
      font-family: var(--nx-font-display);
      font-size: 13.5px;
      font-weight: 600;
    }
    .og-krp-x {
      font-weight: 500;
      color: var(--nx-text-dim);
    }
    .og-krp-off {
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
  `,
})
export class KobRodadasPreviaComponent {
  readonly groups = input.required<readonly KobGroup[]>();
  readonly names = input.required<ReadonlyMap<string, string>>();
  readonly gender = input<KobWordGender>(null);

  protected readonly joinNames = joinNames;
  protected readonly viewId = signal<string | null>(null);
  /** Grupo que sumiu (menos grupos) devolve a prévia ao primeiro. */
  protected readonly current = computed(() => this.groups().find((g) => g.id === this.viewId()) ?? this.groups()[0] ?? null);
  protected readonly rounds = computed(() => {
    const group = this.current();
    return group ? kobRoundsPreview(group, this.names()) : [];
  });
  protected readonly subtitle = computed(() =>
    this.rounds().length > 0
      ? `Ninguém repete ${kobWords(this.gender()).partner}.`
      : 'O rodízio aparece quando o grupo tiver de 4 a 8 atletas.',
  );
}
