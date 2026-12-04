import { Injectable, effect, signal } from '@angular/core';
import type { PrizeDraw } from '../data/prize-draw.model';
import { watchPrizeDraw } from '../data/prize-draws-repository';

/**
 * Estado do sorteio de brindes de um torneio: um listener no doc `prizeDraws/{tournamentId}`.
 * Serve o painel (lista e console) e as páginas públicas (telão e comprovante).
 *
 * `missing` ≠ `error`: doc inexistente quer dizer "nenhum brinde cadastrado ainda" no painel
 * e "link errado" no telão — falha de rede pede outra mensagem.
 *
 * SEM `providedIn`: cada tela provê a sua e o listener morre com ela.
 */
@Injectable()
export class PrizeDrawStore {
  readonly tournamentId = signal<string | null>(null);
  readonly draw = signal<PrizeDraw | null>(null);
  readonly loading = signal(true);
  readonly missing = signal(false);
  readonly error = signal(false);

  constructor() {
    effect((onCleanup) => {
      // Única leitura rastreada: o id. Os `set` abaixo não criam dependência.
      const id = this.tournamentId();
      this.draw.set(null);
      this.missing.set(false);
      this.error.set(false);
      this.loading.set(!!id);
      if (!id) return;

      const unsubscribe = watchPrizeDraw(
        id,
        (draw) => {
          this.draw.set(draw);
          this.missing.set(false);
          this.error.set(false);
          this.loading.set(false);
        },
        () => {
          this.draw.set(null);
          this.missing.set(true);
          this.loading.set(false);
        },
        () => {
          this.error.set(true);
          this.loading.set(false);
        },
      );
      onCleanup(() => unsubscribe());
    });
  }
}
