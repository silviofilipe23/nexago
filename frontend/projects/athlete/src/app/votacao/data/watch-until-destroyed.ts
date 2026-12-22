import type { DestroyRef } from '@angular/core';

type Unsubscribe = () => void;

/**
 * Liga um listener que abre de forma assíncrona (`Promise<Unsubscribe>`) ao ciclo de vida da tela.
 * Se a tela morrer (ou `stop` for chamado) antes de o listener abrir, ele é cancelado assim que
 * abre — sem vazar. Falha ao abrir vai para `onError`. Devolve o `stop`.
 */
export function watchUntilDestroyed(
  pending: Promise<Unsubscribe>,
  destroyRef: DestroyRef,
  onError: (e: unknown) => void,
): Unsubscribe {
  let unsubscribe: Unsubscribe | null = null;
  let stopped = false;
  const stop = () => {
    stopped = true;
    unsubscribe?.();
    unsubscribe = null;
  };
  const removeHook = destroyRef.onDestroy(stop);
  pending
    .then((u) => {
      if (stopped) u();
      else unsubscribe = u;
    })
    .catch((e: unknown) => {
      if (!stopped) onError(e);
    });
  return () => {
    removeHook();
    stop();
  };
}
