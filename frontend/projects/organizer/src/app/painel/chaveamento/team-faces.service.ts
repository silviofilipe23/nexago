import { Injectable, signal } from '@angular/core';
import { fetchBracketFaces, type BracketFace } from './bracket-faces';

/** Elencos (nome + foto) por `teamId`, hidratados sob demanda.
 *
 *  Injetável — e não uma chamada solta a `fetchBracketFaces` — pra que a tela tenha um
 *  ponto de troca no teste: a função vai direto ao Firestore. Provido NO COMPONENTE, não
 *  na raiz: o elenco de uma equipe muda (substituição de atleta), e um cache de sessão
 *  inteira serviria o elenco antigo até o recarregamento da página. */
@Injectable()
export class TeamFacesService {
  private readonly faces = signal<ReadonlyMap<string, BracketFace[]>>(new Map());
  readonly facesByTeam = this.faces.asReadonly();

  private readonly requested = new Set<string>();

  /** Busca o que ainda não foi pedido. Idempotente — pode ser chamado a cada mudança
   *  da lista de partidas. */
  ensure(teamIds: readonly string[]): void {
    const ids = [...new Set(teamIds.map((id) => id.trim()))].filter((id) => id.length > 0 && !this.requested.has(id));
    if (ids.length === 0) return;
    for (const id of ids) this.requested.add(id);
    void this.load(ids);
  }

  private async load(ids: readonly string[]): Promise<void> {
    try {
      const fetched = await fetchBracketFaces(ids);
      this.faces.update((current) => {
        const next = new Map(current);
        for (const [teamId, faces] of fetched) next.set(teamId, faces);
        return next;
      });
    } catch (err) {
      // Sem foto a tela segue com as iniciais; liberar os ids deixa a próxima mudança
      // de partidas tentar de novo.
      for (const id of ids) this.requested.delete(id);
      console.warn('Agendamento: falha ao carregar os elencos', err);
    }
  }
}
