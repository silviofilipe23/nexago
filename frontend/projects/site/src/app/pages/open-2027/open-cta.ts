import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { APP_TOURNAMENTS_URL } from './open-data';

/** O botão da página: sempre leva para os torneios do app. */
@Component({
  selector: 'app-open-cta',
  changeDetection: ChangeDetectionStrategy.OnPush,
  // Sem `display` no host: quem usa decide (utilitário de display no host perde para `hidden`).
  template: `
    <a [href]="url" class="op-cta" [class.op-cta-lg]="large()" data-cursor>
      <span>{{ label() }}</span>
      <span class="op-cta-box" aria-hidden="true">
        <svg viewBox="0 0 24 24" class="size-4" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">
          <path d="M5 12h14M13 6l6 6-6 6" />
        </svg>
      </span>
    </a>
  `,
})
export class OpenCta {
  readonly label = input('Ver torneios no app');
  readonly large = input(false);
  protected readonly url = APP_TOURNAMENTS_URL;
}
