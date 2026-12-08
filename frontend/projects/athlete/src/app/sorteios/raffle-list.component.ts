import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { AuthService } from '../auth/auth.service';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { RAFFLE_API } from './data/raffle-api';
import {
  ENTRY_MODE_TAGS,
  countdownLabel,
  formatDayTime,
  heroImage,
  prizesSummary,
  raffleErrorMessage,
  raffleViewState,
  sortRafflesForList,
  viewStateLabel,
  type RaffleViewState,
} from './raffle.logic';
import type { Raffle } from './raffle.model';

interface RaffleCard {
  raffle: Raffle;
  state: RaffleViewState;
  stateLabel: string;
  /** "Todo mundo" (vale para todos, sem inscrição) ou "Inscrição". */
  modeTag: string;
  image: string | null;
  summary: string;
  /** "Encerra em 3d 04h", "Resultado em 21/12, às 20h", "Sorteado em 21/12, às 20h". */
  when: string | null;
}

function cardOf(raffle: Raffle, nowMs: number): RaffleCard {
  const state = raffleViewState(raffle, nowMs);
  const countdown = countdownLabel(raffle.closesAtMs, nowMs);
  let when: string | null = null;
  if (state === 'open' && countdown) when = `Encerra em ${countdown}`;
  else if (state === 'awaiting_draw' && raffle.drawAtMs) when = `Resultado em ${formatDayTime(raffle.drawAtMs)}`;
  else if (state === 'drawn' && raffle.drawnAtMs) when = `Sorteado em ${formatDayTime(raffle.drawnAtMs)}`;
  return {
    raffle,
    state,
    stateLabel: viewStateLabel(state, raffle.entryMode),
    modeTag: ENTRY_MODE_TAGS[raffle.entryMode],
    image: heroImage(raffle),
    summary: prizesSummary(raffle.prizes),
    when,
  };
}

/** `/sorteios`: os sorteios nexaGO abertos, aguardando resultado e já sorteados. */
@Component({
  selector: 'app-raffle-list',
  imports: [RouterLink, AtPanelShellComponent],
  templateUrl: './raffle-list.component.html',
  styleUrl: './raffle-list.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class RaffleListComponent {
  private readonly api = inject(RAFFLE_API);
  private readonly auth = inject(AuthService);

  protected readonly accountLabel = computed(() => this.auth.user()?.displayName?.trim() || 'Atleta');
  protected readonly loading = signal(true);
  protected readonly error = signal<string | null>(null);
  private readonly raffles = signal<Raffle[]>([]);

  protected readonly cards = computed(() => {
    const now = Date.now();
    return sortRafflesForList(this.raffles(), now).map((r) => cardOf(r, now));
  });

  constructor() {
    void this.load();
  }

  protected async load(): Promise<void> {
    if (!this.api) {
      this.loading.set(false);
      this.error.set('Os sorteios não estão disponíveis por aqui agora.');
      return;
    }
    this.loading.set(true);
    this.error.set(null);
    try {
      this.raffles.set(await this.api.listRaffles());
    } catch (e) {
      this.error.set(raffleErrorMessage(e, 'Não foi possível carregar os sorteios. Tente de novo.'));
    } finally {
      this.loading.set(false);
    }
  }
}
