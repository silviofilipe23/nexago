import { ChangeDetectionStrategy, Component, computed, inject, input, ViewEncapsulation } from '@angular/core';
import { RouterLink, RouterOutlet } from '@angular/router';
import { isKingOfBeachCategory } from '../data/kob-category';
import { PanelContextService } from '../shell/panel-context.service';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';

export type KobHiddenScreen = 'groups' | 'draw';

const COPY: Record<KobHiddenScreen, { title: string; heading: string; text: string }> = {
  groups: {
    title: 'Fase de grupos',
    heading: 'Os grupos ficam no Chaveamento',
    text: 'No Rei/Rainha da Praia, todas as fases, da classificatória à final, aparecem juntas no Chaveamento.',
  },
  draw: {
    title: 'Sorteio ao vivo',
    heading: 'Esta categoria não usa sorteio ao vivo',
    text: 'No Rei/Rainha da Praia, os grupos saem em serpentina, pela ordem de semeadura. Acompanhe tudo no Chaveamento.',
  },
};

/** Envolve as telas que o Rei/Rainha da Praia não usa. Aberta à mão nessa categoria, a rota
 *  mostra para onde ir; em qualquer outro formato, só repassa a tela da rota filha. */
@Component({
  selector: 'og-kob-tela-oculta',
  changeDetection: ChangeDetectionStrategy.OnPush,
  // A tela filha nasce ao lado do `router-outlet`, fora do alcance do estilo encapsulado.
  encapsulation: ViewEncapsulation.None,
  imports: [RouterLink, RouterOutlet, OgIconComponent, OgPageHeaderComponent],
  template: `
    @if (isHidden()) {
      <og-page-header [title]="copy().title" />
      <div class="og-content">
        <section class="og-card og-kth-card">
          <span class="og-kth-icon"><og-icon name="info" [size]="20" /></span>
          <h2>{{ copy().heading }}</h2>
          <p>{{ copy().text }}</p>
          <a class="og-mini-btn og-mini-btn-primary og-kth-link" [routerLink]="ctx.categoryBase() + '/chave'">
            <og-icon name="bracket" [size]="14" />Ir para o Chaveamento
          </a>
        </section>
      </div>
    } @else {
      <router-outlet />
    }
  `,
  styles: `
    /* Repete o elo 4 da cadeia de altura de styles.scss, que só alcança filhos de .og-main. */
    og-kob-tela-oculta > router-outlet + * {
      display: flex;
      flex-direction: column;
      flex: 1;
      min-width: 0;
      min-height: 0;
    }
    .og-kth-card {
      align-items: flex-start;
      gap: 8px;
      max-width: 560px;
      padding: 24px;
    }
    .og-kth-icon {
      color: var(--nx-orange-400);
    }
    .og-kth-card h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-size: 17px;
      font-weight: 700;
    }
    .og-kth-card p {
      margin: 0;
      font-size: 13.5px;
      line-height: 1.55;
      color: var(--nx-text-mute);
    }
    .og-kth-link {
      min-height: 40px;
      margin-top: 8px;
    }
  `,
})
export class KobTelaOcultaComponent {
  protected readonly ctx = inject(PanelContextService);

  /** Vem do `data` da rota. */
  readonly hiddenScreen = input<KobHiddenScreen>('groups');

  protected readonly isHidden = computed(() => isKingOfBeachCategory(this.ctx.category()));
  protected readonly copy = computed(() => COPY[this.hiddenScreen()]);
}
