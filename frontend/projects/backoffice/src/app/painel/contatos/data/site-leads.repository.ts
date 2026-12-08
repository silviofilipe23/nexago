import { Injectable } from '@angular/core';
import {
  Timestamp,
  collection,
  getCountFromServer,
  getDocs,
  limit,
  orderBy,
  query,
  startAfter,
  where,
  type DocumentData,
  type QueryConstraint,
  type QueryDocumentSnapshot,
} from 'firebase/firestore';
import { backofficeDb } from '../../data/firebase';
import { SITE_LEAD_PERSONAS, toSiteLead, type SiteLead, type SiteLeadPersona } from './site-leads';

/** Opaco para a tela: só volta para o repositório pedir a próxima página. */
export type SiteLeadsCursor = QueryDocumentSnapshot<DocumentData>;

export interface SiteLeadsPage {
  rows: SiteLead[];
  /** `null` quando não há mais contatos depois desta página. */
  next: SiteLeadsCursor | null;
}

export const SITE_LEADS_PAGE_SIZE = 25;

const COLLECTION = 'leads';

function createdAtOf(snap: SiteLeadsCursor): Date | null {
  const value = snap.data()['createdAt'];
  return value instanceof Timestamp ? value.toDate() : null;
}

/**
 * Leitura paginada dos contatos do site, mais recentes primeiro.
 *
 * Com filtro de persona a consulta é `persona ==` + `orderBy(createdAt desc)`,
 * que precisa do índice composto de `leads` em `firestore.indexes.json`.
 */
@Injectable({ providedIn: 'root' })
export class SiteLeadsRepository {
  async listPage(
    persona: SiteLeadPersona | null,
    after: SiteLeadsCursor | null,
    pageSize = SITE_LEADS_PAGE_SIZE,
  ): Promise<SiteLeadsPage> {
    const constraints: QueryConstraint[] = [];
    if (persona) {
      constraints.push(where('persona', '==', persona));
    }
    constraints.push(orderBy('createdAt', 'desc'));
    if (after) {
      constraints.push(startAfter(after));
    }
    // Um a mais para saber se existe próxima página sem uma leitura extra.
    constraints.push(limit(pageSize + 1));

    const snap = await getDocs(query(collection(backofficeDb(), COLLECTION), ...constraints));
    const docs = snap.docs.slice(0, pageSize);
    return {
      rows: docs.map((d) => toSiteLead(d.id, d.data(), createdAtOf(d))),
      next: snap.docs.length > pageSize ? docs[docs.length - 1]! : null,
    };
  }

  /** Total por persona (agregação `count`, sem ler os documentos). */
  async countByPersona(): Promise<Record<SiteLeadPersona, number>> {
    const leads = collection(backofficeDb(), COLLECTION);
    const counts = await Promise.all(
      SITE_LEAD_PERSONAS.map(async (persona) => {
        const snap = await getCountFromServer(query(leads, where('persona', '==', persona)));
        return [persona, snap.data().count] as const;
      }),
    );
    return Object.fromEntries(counts) as Record<SiteLeadPersona, number>;
  }
}
