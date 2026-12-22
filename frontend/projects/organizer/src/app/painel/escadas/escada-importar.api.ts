import { Injectable } from '@angular/core';
import { searchAthletes, type AthleteSearchResult } from '../data/athlete-search-repository';
import { importLadderEntries, type LadderInvite } from '../data/ladders-repository';

/** O que a importação da lista usa do servidor: a busca de conta e o envio. Fica num serviço
 *  para a spec trocar por um falso sem Firebase. */
@Injectable({ providedIn: 'root' })
export class EscadaImportarApi {
  search(term: string, excludeUids: readonly string[]): Promise<AthleteSearchResult[]> {
    return searchAthletes(term, excludeUids, { requireServer: true });
  }

  importEntries(
    ladderId: string,
    divisionId: string,
    rows: Record<string, unknown>[],
  ): Promise<{ imported: number; invites: LadderInvite[] }> {
    return importLadderEntries(ladderId, divisionId, rows);
  }
}
