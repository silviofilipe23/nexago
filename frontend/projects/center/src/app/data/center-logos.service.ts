import { Injectable, InjectionToken, inject, signal } from '@angular/core';
import { doc, getDoc } from 'firebase/firestore';
import { CenterContextService } from '../core/center-context.service';
import { CENTERS, db } from './firebase';
import { httpsUrlOrNull } from './mappers';

/** Lê o avatar (logo) de um centro. Sem logo, ou sem acesso, volta `null`. */
export type CenterLogoLoader = (centerId: string) => Promise<string | null>;

async function loadFromCenterDoc(centerId: string): Promise<string | null> {
  const snap = await getDoc(doc(db(), CENTERS, centerId));
  return httpsUrlOrNull(snap.data()?.['logoUrl']);
}

export const CENTER_LOGO_LOADER = new InjectionToken<CenterLogoLoader>('CENTER_LOGO_LOADER', {
  providedIn: 'root',
  factory: () => loadFromCenterDoc,
});

/**
 * Avatar dos centros no portal. O centro aberto vem ao vivo do contexto (trocar o avatar aparece
 * na hora). Os outros centros do seletor e da tela "Seus centros" são lidos uma vez por sessão,
 * e só os de vínculo ativo — a rule só deixa membro ler o doc do centro. Convite ainda não aceito
 * fica com as iniciais.
 */
@Injectable({ providedIn: 'root' })
export class CenterLogosService {
  private readonly ctx = inject(CenterContextService);
  private readonly load = inject(CENTER_LOGO_LOADER);
  private readonly logos = signal<ReadonlyMap<string, string | null>>(new Map());
  private readonly requested = new Set<string>();

  /** Logo do centro `centerId`; `null` enquanto carrega ou quando não há. */
  byCenter(centerId: string | null | undefined): string | null {
    if (!centerId) return null;
    const open = this.ctx.center();
    if (open?.id === centerId) return open.logoUrl;
    if (!this.ctx.activeMemberships().some((m) => m.centerId === centerId)) return null;
    this.request(centerId);
    return this.logos().get(centerId) ?? null;
  }

  private request(centerId: string): void {
    if (this.requested.has(centerId)) return;
    this.requested.add(centerId);
    // Fora do contexto reativo do template: a escrita no signal vem depois.
    queueMicrotask(() => void this.fetch(centerId));
  }

  private async fetch(centerId: string): Promise<void> {
    let url: string | null = null;
    try {
      url = await this.load(centerId);
    } catch (err) {
      // Sem logo não quebra nada (ficam as iniciais); não é pedido de novo nesta sessão.
      console.warn('[logos] centro', (err as { code?: string }).code ?? err);
    }
    this.logos.update((prev) => new Map(prev).set(centerId, url));
  }
}
