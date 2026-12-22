import { ChangeDetectionStrategy, Component, computed, inject } from '@angular/core';
import { CategoryBracketComponent } from '../../category/category-bracket.component';
import { CategoryPhasesComponent } from '../../category/category-phases.component';
import { TournamentLiveStore } from '../../tournament-live.store';

/** A chave da categoria em foco — ou, no Rei/Rainha da Praia, as fases dela, que ocupam o lugar
 *  da chave. Existe só para alimentar o `categoryIdInput` dos dois componentes, que fora do Focus
 *  leem a categoria da rota — esta rota não tem `:categoriaId`. Não adiciona chrome próprio: a
 *  casca do Focus já cuida disso. */
@Component({
  selector: 'app-focus-bracket',
  imports: [CategoryBracketComponent, CategoryPhasesComponent],
  template: `
    @if (isKingOfBeach()) {
      <app-category-phases [categoryIdInput]="store.focusCategoryId()" />
    } @else {
      <app-category-bracket [categoryIdInput]="store.focusCategoryId()" />
    }
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class FocusBracketComponent {
  protected readonly store = inject(TournamentLiveStore);

  protected readonly isKingOfBeach = computed(() => this.store.isKingOfBeachCategory(this.store.focusCategoryId()));
}
