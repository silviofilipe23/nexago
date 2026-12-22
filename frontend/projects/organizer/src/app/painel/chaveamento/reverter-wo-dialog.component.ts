import { ChangeDetectionStrategy, Component, computed, input, output, signal } from '@angular/core';
import type { TournamentMatch } from '../data/matches-repository';
import { revertMatchWalkover } from '../data/organizer-ops.service';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';

/** Final da categoria — reverter também desfaz o campeão (mesma regra de `isFinalMatchType`). */
function isFinalMatch(matchType: string): boolean {
  const t = matchType.trim().toLowerCase();
  return t === 'final' || t === 'grand final' || t === 'grand_final';
}

/** Rei/Rainha da Praia: a vitória vale pontos na tabela, não vaga na partida seguinte. */
function revertKobWalkoverMessage(match: Pick<TournamentMatch, 'team1Label' | 'team2Label' | 'winnerSide' | 'matchType' | 'kob'>): string {
  const winner = match.winnerSide === 1 ? match.team1Label : match.winnerSide === 2 ? match.team2Label : 'quem venceu';
  const consequence = match.kob?.isFinal ? 'O título da categoria é desfeito.' : `Os pontos de ${winner} saem da classificação.`;
  return `A partida volta para "agendada", sem resultado, para ser jogada ou lançada de novo. ${consequence}`;
}

/** Texto de consequência do "Reverter W.O.". Exportada para teste. */
export function revertWalkoverMessage(match: Pick<TournamentMatch, 'team1Label' | 'team2Label' | 'winnerSide' | 'matchType' | 'kob'>): string {
  if (match.kob) return revertKobWalkoverMessage(match);
  const winner = match.winnerSide === 1 ? match.team1Label : match.winnerSide === 2 ? match.team2Label : 'a dupla vencedora';
  const final = isFinalMatch(match.matchType) ? ' O campeão da categoria é desfeito.' : ` ${winner} sai da próxima fase da chave.`;
  return `A partida volta para "agendada", sem resultado, para ser jogada ou lançada de novo.${final} Se a próxima partida já começou, a reversão é recusada.`;
}

/** Confirmação + chamada do `revertMatchWalkover`. Quem abre só passa a partida e recarrega
 *  os jogos em `reverted`; o erro do servidor (ex.: próxima partida já começou) aparece no
 *  próprio diálogo. */
@Component({
  selector: 'og-reverter-wo-dialog',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgConfirmDialogComponent],
  template: `
    <og-confirm-dialog
      title="Reverter W.O.?"
      [message]="message()"
      confirmLabel="Reverter W.O."
      [destructive]="true"
      [busy]="busy()"
      [error]="error()"
      (confirmed)="confirm()"
      (cancelled)="dismiss()"
    />
  `,
})
export class OgReverterWoDialogComponent {
  readonly match = input.required<TournamentMatch>();
  readonly reverted = output<void>();
  readonly cancelled = output<void>();

  protected readonly busy = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly message = computed(() => revertWalkoverMessage(this.match()));

  protected async confirm(): Promise<void> {
    if (this.busy()) return;
    this.busy.set(true);
    this.error.set(null);
    try {
      await revertMatchWalkover(this.match().id);
      this.reverted.emit();
    } catch (e) {
      this.error.set((e as Error).message || 'Falha ao reverter o W.O.');
    } finally {
      this.busy.set(false);
    }
  }

  protected dismiss(): void {
    if (this.busy()) return;
    this.cancelled.emit();
  }
}
