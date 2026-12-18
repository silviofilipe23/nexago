import { ChangeDetectionStrategy, Component, computed, inject, input, signal } from '@angular/core';
import { CenterLogosService } from '../data/center-logos.service';
import { centerGradient, initialsOf } from '../domain/models';

/**
 * Avatar do centro (CtCenterAv): o logo enviado em Configurações › Dados, ou o quadradinho com
 * gradiente + iniciais. `photoUrl` força uma imagem (prévia do envio); sem ele, o logo vem do
 * `CenterLogosService` pelo id.
 */
@Component({
  selector: 'ct-center-avatar',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <span [style.width.px]="size()" [style.height.px]="size()" [style.border-radius.px]="size() * 0.32" [style.font-size.px]="size() * 0.34" [style.background]="url() ? null : bg()">
      @if (url(); as src) {
        <img [src]="src" alt="" (error)="failed.set(src)" />
      } @else {
        {{ ini() }}
      }
    </span>
  `,
  styles: `
    :host { display: inline-flex; flex: none; }
    span { display: grid; place-items: center; overflow: hidden; font-family: var(--nx-font-display); font-weight: 800; color: #fff; background: var(--nx-surface-2); }
    img { width: 100%; height: 100%; object-fit: cover; display: block; }
  `,
})
export class CenterAvatarComponent {
  private readonly logos = inject(CenterLogosService);

  readonly id = input.required<string>();
  readonly name = input.required<string>();
  readonly size = input(28);
  readonly photoUrl = input<string | null | undefined>(undefined);

  /** URL que não carregou (apagada, sem rede): volta às iniciais. */
  protected readonly failed = signal<string | null>(null);
  protected readonly ini = computed(() => initialsOf(this.name()));
  protected readonly bg = computed(() => centerGradient(this.id()));
  protected readonly url = computed(() => {
    const forced = this.photoUrl();
    const src = forced !== undefined ? forced : this.logos.byCenter(this.id());
    return src && src !== this.failed() ? src : null;
  });
}
