import { ChangeDetectionStrategy, Component, computed, inject, input } from '@angular/core';
import { NxToastService } from '../shared/feedback';
import {
  formatDayTime,
  formatLuckyNumber,
  raffleShareText,
  raffleUrl,
  referralExplanation,
  ticketsExplanation,
  whatsappShareUrl,
} from './raffle.logic';
import type { Raffle, RaffleEntry } from './raffle.model';

/**
 * "Você está participando": número da sorte, chances e, com indicação ligada e inscrições abertas,
 * o link pessoal (`?ref=`) para copiar ou mandar no WhatsApp.
 */
@Component({
  selector: 'app-raffle-entry-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './raffle-entry-card.component.html',
  styleUrl: './raffle-entry-card.component.scss',
})
export class RaffleEntryCardComponent {
  private readonly toast = inject(NxToastService);

  readonly raffle = input.required<Raffle>();
  readonly entry = input.required<RaffleEntry>();
  /** Só com inscrições abertas o convite ainda vale chance. */
  readonly canInvite = input(false);
  /** Aviso embaixo do título (ex.: atleta incluído pela equipe no sorteio `selected`). */
  readonly note = input<string | null>(null);

  protected readonly luckyNumber = computed(() => formatLuckyNumber(this.entry().luckyNumber));
  protected readonly ticketsText = computed(() => ticketsExplanation(this.entry(), this.raffle().referral));
  protected readonly showReferral = computed(() => this.canInvite() && this.raffle().referral.enabled);
  protected readonly shareUrl = computed(() => raffleUrl(this.raffle().id, this.entry().refCode));
  protected readonly bonusText = computed(() => referralExplanation(this.raffle().referral));
  protected readonly whatsappUrl = computed(() =>
    whatsappShareUrl(raffleShareText(this.raffle().title, this.shareUrl())),
  );
  protected readonly drawLine = computed(() => {
    const drawAt = this.raffle().drawAtMs;
    return drawAt ? `Sorteio ${formatDayTime(drawAt)}. Avisamos por notificação.` : 'Avisamos por notificação quando sair o resultado.';
  });

  protected async copyLink(): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.shareUrl());
      this.toast.success('Link copiado', 'Mande para os amigos entrarem pelo seu convite.');
    } catch {
      this.toast.error('Não foi possível copiar', 'Selecione o link e copie manualmente.');
    }
  }
}
