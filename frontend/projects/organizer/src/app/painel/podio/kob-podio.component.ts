import { ChangeDetectionStrategy, Component, computed, effect, input, signal, untracked } from '@angular/core';
import type { TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import { initialsOf } from '../data/mock-data';
import { firstAndLastName } from '../inscricoes/inscricoes-story';
import { OgAvatarComponent } from '../ui/avatar.component';
import { buildKobPodioView, kobGenderOf, type KobPodioView } from './kob-podio-view';
import { matchLabelsByTeam, type PodioPlaceNumber, type PodioTeamSource } from './podio';
import { fetchCategory, fetchPodioSources, needsFreshKobCategory } from './podio-sources';

/** Do meio para as pontas, como num pódio de verdade: 2º, 1º, 3º. */
const VISUAL_ORDER: readonly PodioPlaceNumber[] = [2, 1, 3];
const CHAMPION_AVATAR = 84;
const PLACE_AVATAR = 60;

/** Pódio de atletas do Rei/Rainha da Praia: degraus, campanha de quem venceu e as parceiras. */
@Component({
  selector: 'og-kob-podio',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent],
  templateUrl: './kob-podio.component.html',
  styleUrl: './kob-podio.component.scss',
})
export class OgKobPodioComponent {
  readonly matches = input.required<readonly TournamentMatch[]>();
  readonly category = input.required<OrganizerTournamentCategory>();

  private readonly sources = signal<ReadonlyMap<string, PodioTeamSource>>(new Map());
  private readonly freshCategory = signal<OrganizerTournamentCategory | null>(null);
  protected readonly loadingThird = signal(false);
  protected readonly error = signal<string | null>(null);

  private readonly effectiveCategory = computed(() => {
    const fresh = this.freshCategory();
    return fresh?.id === this.category().id && needsFreshKobCategory(this.matches(), this.category()) ? fresh : this.category();
  });
  private readonly labels = computed(() => matchLabelsByTeam(this.matches()));

  protected readonly view = computed<KobPodioView | null>(() =>
    buildKobPodioView(this.matches(), this.effectiveCategory(), (id) => this.nameOf(id)),
  );
  protected readonly steps = computed(() =>
    VISUAL_ORDER.flatMap((place) => this.view()?.places.filter((step) => step.place === place) ?? []),
  );
  protected readonly emptyMessage = computed(() =>
    kobGenderOf(this.category().gender) === 'female'
      ? 'O pódio aparece aqui quando a final tiver uma vencedora.'
      : 'O pódio aparece aqui quando a final tiver um vencedor.',
  );

  constructor() {
    effect(() => {
      const category = this.category();
      if (needsFreshKobCategory(this.matches(), category)) untracked(() => void this.loadThird(category));
    });
    effect(() => {
      const view = this.view();
      const ids = [...(view?.places ?? []), ...(view?.partners.rows ?? [])].map((row) => row.athleteId);
      untracked(() => void this.loadSources(ids));
    });
  }

  protected avatarSize(place: PodioPlaceNumber): number {
    return place === 1 ? CHAMPION_AVATAR : PLACE_AVATAR;
  }

  /** As mesmas do resto da aba Chave: saem do nome inteiro, não do encurtado que está na tela. */
  protected initials(athleteId: string): string {
    return initialsOf(this.fullNameOf(athleteId));
  }

  protected photoOf(athleteId: string): string | null {
    return this.sources().get(athleteId)?.members[0]?.photoUrl ?? null;
  }

  protected retry(): void {
    this.error.set(null);
    void this.loadThird(this.category());
  }

  private fullNameOf(athleteId: string): string {
    const profile = this.sources().get(athleteId)?.members[0]?.name.trim();
    return profile || this.labels().get(athleteId) || '';
  }

  private nameOf(athleteId: string): string {
    return firstAndLastName(this.fullNameOf(athleteId));
  }

  /** O torneio em memória pode ser de antes da final: relê a categoria para ter o 3º lugar. */
  private async loadThird(category: OrganizerTournamentCategory): Promise<void> {
    const tournamentId = this.matches().find((m) => m.categoryId === category.id)?.tournamentId;
    if (!tournamentId || this.loadingThird()) return;
    this.loadingThird.set(true);
    try {
      this.freshCategory.set(await fetchCategory(tournamentId, category.id));
    } catch {
      this.error.set('Não foi possível carregar o 3º lugar agora.');
    } finally {
      this.loadingThird.set(false);
    }
  }

  private async loadSources(ids: readonly string[]): Promise<void> {
    const missing = [...new Set(ids)].filter((id) => id && !this.sources().has(id));
    if (missing.length === 0) return;
    try {
      const fetched = await fetchPodioSources(missing);
      // Quem não veio entra vazio: sem isso cada mudança nas partidas buscaria de novo.
      const settled = missing.map((id): [string, PodioTeamSource] => [id, fetched.get(id) ?? { teamName: null, members: [] }]);
      this.sources.update((current) => new Map([...current, ...settled]));
    } catch {
      // Foto é acessória: os nomes gravados nas partidas continuam na tela, com as iniciais.
    }
  }
}
