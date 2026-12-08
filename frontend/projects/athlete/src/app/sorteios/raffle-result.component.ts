import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import {
  LOG_KIND_LABELS,
  WINNER_STATUS_LABELS,
  competitorsLabel,
  formatDayTime,
  initialsOf,
  optionalLuckyNumber,
  winnerRows,
} from './raffle.logic';
import type { Raffle } from './raffle.model';

/**
 * Resultado público: ganhadores (nome público + prêmio + número da sorte), suplentes e o comprovante
 * (resumo das entradas e o registro com hash encadeado), para quem quiser conferir. No `everyone`
 * não há número da sorte: só nome e prêmio, e o total que concorreu.
 */
@Component({
  selector: 'app-raffle-result',
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './raffle-result.component.html',
  styleUrl: './raffle-result.component.scss',
})
export class RaffleResultComponent {
  readonly raffle = input.required<Raffle>();

  protected readonly rows = computed(() => winnerRows(this.raffle()));
  protected readonly alternates = computed(() => this.raffle().alternatesList);
  protected readonly prizeNames = computed(() => new Map(this.raffle().prizes.map((p) => [p.id, p.name])));
  protected readonly everyone = computed(() => this.raffle().entryMode === 'everyone');
  protected readonly competitors = computed(() => competitorsLabel(this.raffle()));

  protected readonly statusLabels = WINNER_STATUS_LABELS;
  protected readonly logLabels = LOG_KIND_LABELS;
  protected readonly lucky = optionalLuckyNumber;
  protected readonly initials = initialsOf;
  protected readonly dayTime = formatDayTime;
}
