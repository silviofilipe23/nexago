import { Directive, input } from '@angular/core';

/** Inclinação máxima padrão, em graus: a dos cartões de categorias. */
export const DEFAULT_MAX_TILT_DEG = 7;

export interface Tilt {
  /** Rotação no eixo X, em graus: positiva quando o ponteiro está na metade de cima. */
  readonly x: number;
  /** Rotação no eixo Y, em graus: positiva quando o ponteiro está na metade direita. */
  readonly y: number;
}

/** Inclinação para um ponteiro em `x`/`y`, dados como fração (0 a 1) da caixa do elemento. */
export function tiltFor(x: number, y: number, maxDeg: number): Tilt {
  return { x: (0.5 - y) * maxDeg * 2, y: (x - 0.5) * maxDeg * 2 };
}

/**
 * Inclinação na direção do ponteiro. A diretiva só escuta o mouse e grava as variáveis no
 * elemento; quem desenha é a classe global `op-tilt`, posta no próprio elemento (cartões) ou num
 * filho (título do hero, cuja caixa fica parada para o ponteiro não escapar dela ao inclinar). Um
 * brilho pode ler `--glow-x`/`--glow-y`. Só com mouse: no toque nada muda.
 */
@Directive({
  selector: '[opTilt]',
  host: { '(pointermove)': 'tilt($event)', '(pointerleave)': 'reset($event)' },
})
export class OpenTilt {
  /** Inclinação máxima, em graus. Elementos largos pedem menos, para a borda não sair da tela. */
  readonly opTilt = input(DEFAULT_MAX_TILT_DEG, { transform: (value: number | '') => (value === '' ? DEFAULT_MAX_TILT_DEG : value) });

  protected tilt(event: PointerEvent): void {
    if (event.pointerType !== 'mouse') return;
    const element = event.currentTarget as HTMLElement;
    const box = element.getBoundingClientRect();
    const x = (event.clientX - box.left) / box.width;
    const y = (event.clientY - box.top) / box.height;
    const tilt = tiltFor(x, y, this.opTilt());
    element.style.setProperty('--tilt-x', `${tilt.x}deg`);
    element.style.setProperty('--tilt-y', `${tilt.y}deg`);
    element.style.setProperty('--glow-x', `${x * 100}%`);
    element.style.setProperty('--glow-y', `${y * 100}%`);
  }

  protected reset(event: PointerEvent): void {
    const element = event.currentTarget as HTMLElement;
    element.style.removeProperty('--tilt-x');
    element.style.removeProperty('--tilt-y');
  }
}
