import { ChangeDetectionStrategy, Component, DestroyRef, effect, inject, input, signal } from '@angular/core';
import { awardTitle, VOTING_AWARDS_API, type VotingAwardDoc } from './voting-awards';

/**
 * "Destaques" do perfil público (canvas R2): o selo de quem foi eleito por votação, visível a qualquer
 * visitante. Carrega por conta própria e sem segurar o perfil; sem prêmios ou com erro, não renderiza nada.
 */
@Component({
  selector: 'app-voting-awards-section',
  template: `
    @if (awards().length > 0) {
      <div class="va-card">
        <h2 class="va-heading">Destaques</h2>
        <div class="va-list">
          @for (a of awards(); track a.id) {
            <div class="va-item">
              <span class="va-ico" aria-hidden="true">
                <svg width="22" height="22" viewBox="0 0 24 24" fill="currentColor"><path d="M12 3l2.7 5.6 6.1.8-4.5 4.2 1.1 6.1L12 16.8 6.6 19.7l1.1-6.1L3.2 9.4l6.1-.8z" /></svg>
              </span>
              <span class="va-body">
                <span class="va-title">{{ title(a) }}</span>
                <span class="va-sub">Eleito por votação</span>
              </span>
            </div>
          }
        </div>
      </div>
    }
  `,
  styles: `
    :host {
      display: contents;
    }
    .va-card {
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-5);
      padding: 20px;
      display: flex;
      flex-direction: column;
      gap: 10px;
      min-width: 0;
    }
    .va-heading {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 17px;
      letter-spacing: -0.01em;
      color: var(--nx-text);
      margin: 0;
    }
    .va-list {
      display: flex;
      flex-direction: column;
      gap: 10px;
    }
    .va-item {
      display: flex;
      align-items: center;
      gap: 12px;
      padding: 12px;
      border: 1px solid rgba(255, 201, 74, 0.55);
      border-radius: 14px;
    }
    .va-ico {
      display: grid;
      place-items: center;
      width: 40px;
      height: 40px;
      flex: none;
      border-radius: 12px;
      background: rgba(255, 201, 74, 0.16);
      color: #ffc94a;
    }
    .va-body {
      display: flex;
      flex-direction: column;
      gap: 2px;
      min-width: 0;
    }
    .va-title {
      font-family: var(--nx-font-ui);
      font-weight: 600;
      font-size: 14px;
      color: var(--nx-text);
    }
    .va-sub {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: #ffc94a;
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class VotingAwardsSectionComponent {
  private readonly api = inject(VOTING_AWARDS_API);
  private readonly destroyRef = inject(DestroyRef);

  readonly uid = input.required<string>();

  protected readonly awards = signal<readonly VotingAwardDoc[]>([]);
  protected readonly title = awardTitle;

  constructor() {
    const api = this.api;
    if (!api) return;
    effect((onCleanup) => {
      const uid = this.uid();
      if (!uid) return;
      let cancelled = false;
      onCleanup(() => (cancelled = true));
      this.destroyRef.onDestroy(() => (cancelled = true));
      api
        .load(uid)
        .then((list) => {
          if (!cancelled) this.awards.set(list);
        })
        .catch(() => {
          if (!cancelled) this.awards.set([]);
        });
    });
  }
}
