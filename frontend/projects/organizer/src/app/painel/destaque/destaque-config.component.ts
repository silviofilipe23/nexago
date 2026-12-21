import { ChangeDetectionStrategy, Component } from '@angular/core';

/** Esqueleto: o conteúdo real entra nas tasks seguintes do plano B. */
@Component({
  selector: 'og-destaque-config',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: '<p>Destaque</p>',
})
export class DestaqueConfigComponent {}
