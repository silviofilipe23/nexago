import { NgTemplateOutlet } from '@angular/common';
import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import { kobGenderOf, kobPhasesOf } from '../kob/kob-category';
import { kobPhasesScreenOf, type KobPhasesScreenView, type KobScreenDeps } from '../kob/kob-phases-screen';
import { TournamentLiveStore } from '../tournament-live.store';
import { parentCategoryId } from './category-route';

/**
 * Sub-visão "Fases": o Rei/Rainha da Praia da categoria — classificatória, segunda fase, final e
 * pódio — no lugar de "Chave", que o formato não tem.
 *
 * Só leitura: o atleta vê as tabelas individuais e os jogos de cada rodada, nunca os empates a
 * confirmar nem as ações do organizador. Tudo sai das partidas ao vivo do `TournamentLiveStore`
 * (`kobPhasesOf`) e vira texto de tela em `kobPhasesScreenOf`, as duas puras e testadas à parte.
 */
@Component({
  selector: 'app-category-phases',
  imports: [NgTemplateOutlet, RouterLink],
  templateUrl: './category-phases.component.html',
  styleUrl: './category-phases.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class CategoryPhasesComponent {
  protected readonly store = inject(TournamentLiveStore);
  private readonly destroyRef = inject(DestroyRef);
  private readonly routeCategoryId = parentCategoryId();

  /** A rota do Focus não tem `:categoriaId`: o wrapper de lá passa a categoria em foco por aqui.
   *  Vazio ou ausente, vale a categoria da rota-pai. */
  readonly categoryIdInput = input<string | null>(null);

  constructor() {
    // Placar lançado na mesa muda a tabela e o corte na hora, sem recarregar.
    this.destroyRef.onDestroy(this.store.acquireLive());
  }

  private readonly categoryId = computed(() => this.categoryIdInput() || this.routeCategoryId());

  protected readonly screen = computed<KobPhasesScreenView | null>(() => {
    const category = this.store.categoryById(this.categoryId());
    const phases = kobPhasesOf(category, this.store.matchesOfCategory(this.categoryId()));
    if (!category?.kob || !phases) return null;
    const deps: KobScreenDeps = {
      gender: kobGenderOf(category),
      myAthleteIds: this.store.myTeamIds(),
      athleteNameOf: (soloTeamId) => this.store.athleteNameOf(soloTeamId),
      athletePlayerOf: (soloTeamId) => this.store.athletePlayerOf(soloTeamId),
      sideNameOf: (m, side) => this.store.matchSideOf(m, side).name,
    };
    return kobPhasesScreenOf(deps, phases, category.kob.config.qualifiers);
  });
}
