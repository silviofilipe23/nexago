import { ChangeDetectionStrategy, Component } from '@angular/core';

/** Esqueleto: o conteúdo real entra nas tasks seguintes do plano B. */
@Component({
  selector: 'og-destaque-overview',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: '<p>Destaque</p>',
})
export class DestaqueOverviewComponent {}
