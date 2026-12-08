import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import {
  LOG_KIND_LABELS,
  WINNER_STATUS_LABELS,
  formatDayTime,
  formatLuckyNumber,
  initialsOf,
  winnerRows,
} from './raffle.logic';
import type { Raffle } from './raffle.model';

/**
 * Resultado público: ganhadores (nome público + prêmio + número da sorte), suplentes e o comprovante
 * (resumo das entradas e o registro com hash encadeado), para quem quiser conferir.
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

  protected readonly statusLabels = WINNER_STATUS_LABELS;
  protected readonly logLabels = LOG_KIND_LABELS;
  protected readonly lucky = formatLuckyNumber;
  protected readonly initials = initialsOf;
  protected readonly dayTime = formatDayTime;
}
