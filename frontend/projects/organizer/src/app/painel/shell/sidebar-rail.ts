import { DestroyRef, Directive, ElementRef, Injectable, computed, inject, input, signal } from '@angular/core';

/** A escolha é de quem opera, não do torneio: fica no navegador. `'1'` = menu recolhido. */
export const SIDEBAR_RAIL_STORAGE_KEY = 'nexago-organizer-sidebar-rail';

/** Distância entre o item do trilho e a etiqueta com o nome dele. */
const TIP_GAP_PX = 10;

/** Etiqueta do item sob o ponteiro (ou com foco) no menu recolhido — em coordenadas da janela. */
export interface RailTip {
  text: string;
  top: number;
  left: number;
}

function readPreference(): boolean {
  try {
    return localStorage.getItem(SIDEBAR_RAIL_STORAGE_KEY) === '1';
  } catch {
    return false; // navegador sem armazenamento: menu aberto, como sempre foi
  }
}

function tipFor(anchor: HTMLElement, text: string): RailTip {
  const rect = anchor.getBoundingClientRect();
  return { text, top: rect.top + rect.height / 2, left: rect.right + TIP_GAP_PX };
}

/**
 * Estado do menu lateral recolhido ("trilho": só os ícones, 68px em vez de 236px).
 *
 * São duas coisas diferentes, e por isso dois sinais: o que a pessoa ESCOLHEU (`preferred`,
 * guardado no navegador) e o que está VALENDO (`active`). Abaixo de 1024px o menu já é gaveta
 * e o trilho não existe — a escolha fica guardada e volta a valer quando a janela alarga.
 *
 * Provido pelo shell do painel: uma instância por painel montado.
 */
@Injectable()
export class SidebarRailService {
  /** O que a pessoa escolheu, mesmo que a largura de agora não deixe aplicar. */
  readonly preferred = signal(readPreference());
  /** `true` abaixo de 1024px, onde a sidebar sai do fluxo e vira gaveta. Quem escreve é o shell. */
  readonly narrow = signal(false);
  readonly active = computed(() => this.preferred() && !this.narrow());

  /** A etiqueta anda junto do item que a pediu: é dele que sai a posição ao rolar o menu. */
  private readonly shown = signal<{ anchor: HTMLElement; tip: RailTip } | null>(null);
  /** Nunca sobrevive ao trilho: se a janela estreita com a etiqueta aberta, ela some junto. */
  readonly tip = computed<RailTip | null>(() => (this.active() ? (this.shown()?.tip ?? null) : null));

  toggle(): void {
    const next = !this.preferred();
    this.preferred.set(next);
    // O item muda de lugar junto com a largura: a etiqueta apontaria pro vazio.
    this.hideTip();
    try {
      localStorage.setItem(SIDEBAR_RAIL_STORAGE_KEY, next ? '1' : '0');
    } catch {
      // Sem armazenamento a escolha vale só até recarregar — nada a avisar.
    }
  }

  /** Só com o menu recolhido: aberto, o nome do item já está escrito ao lado do ícone. */
  showTip(anchor: HTMLElement, text: string): void {
    const label = text.trim();
    if (!this.active() || !label) return;
    this.shown.set({ anchor, tip: tipFor(anchor, label) });
  }

  hideTip(): void {
    this.shown.set(null);
  }

  /** O item saiu do DOM (o menu troca de itens sem mudar de rota): a etiqueta dele vai junto. */
  releaseTip(anchor: HTMLElement): void {
    if (this.shown()?.anchor === anchor) this.hideTip();
  }

  /**
   * O menu rolou. A etiqueta acompanha o item em vez de sumir: quem navega por Tab até um item
   * fora da vista faz o navegador rolar o menu logo depois do foco, e apagar aqui deixaria
   * justamente esses itens sem nome. Some só se o item saiu da área visível.
   */
  followScroll(viewport: HTMLElement): void {
    const shown = this.shown();
    if (!shown) return;
    const tip = tipFor(shown.anchor, shown.tip.text);
    const bounds = viewport.getBoundingClientRect();
    if (tip.top < bounds.top || tip.top > bounds.bottom) {
      this.hideTip();
      return;
    }
    this.shown.set({ anchor: shown.anchor, tip });
  }
}

/**
 * Nome do item no menu recolhido. O rótulo continua no DOM (escondido só da vista), então
 * leitor de tela não depende disto — é pra quem enxerga só o ícone.
 *
 * A etiqueta é desenhada pelo shell, fora da sidebar: ali dentro o `overflow` da rolagem
 * cortaria qualquer coisa que saísse dos 68px.
 */
@Directive({
  selector: '[ogRailTip]',
  host: {
    '(pointerenter)': 'showOnHover($event)',
    '(focus)': 'showOnKeyboardFocus()',
    '(pointerleave)': 'rail.hideTip()',
    '(blur)': 'rail.hideTip()',
    '(click)': 'rail.hideTip()',
  },
})
export class OgRailTipDirective {
  protected readonly rail = inject(SidebarRailService);
  private readonly el: ElementRef<HTMLElement> = inject(ElementRef);

  readonly ogRailTip = input.required<string>();

  constructor() {
    inject(DestroyRef).onDestroy(() => this.rail.releaseTip(this.el.nativeElement));
  }

  /** No dedo não há "passar por cima": o toque mostraria a etiqueta e o clique do mesmo
   *  toque a apagaria — um lampejo. Fica pra mouse e caneta. */
  protected showOnHover(event: PointerEvent): void {
    if (event.pointerType !== 'touch') this.show();
  }

  /** Clique também dá foco, e ali a etiqueta já veio (e já foi) com o ponteiro. */
  protected showOnKeyboardFocus(): void {
    if (this.el.nativeElement.matches(':focus-visible')) this.show();
  }

  private show(): void {
    this.rail.showTip(this.el.nativeElement, this.ogRailTip());
  }
}
