import { Injectable } from '@angular/core';
import { isBracketEligible } from '../data/bracket-eligibility';
import { listInscriptions } from '../data/inscriptions-repository';
import { kobBuildFinal, kobBuildSecondStage, type KobBuildFinalParams, type KobBuildSecondStageParams } from '../data/organizer-ops.service';

/** Atleta com inscrição confirmada na categoria; `id` é o da equipe solo. */
export interface KobAthlete {
  id: string;
  name: string;
  photoUrl: string | null;
}

/** O que a tela das fases do Rei/Rainha da Praia lê e manda ao servidor. Um lugar só para o
 *  teste trocar. */
@Injectable({ providedIn: 'root' })
export class KobFasesGateway {
  /** Pedidos de releitura já feitos: a tela remonta quando o torneio recarrega, e sem esta
   *  memória um retrato que nunca chega viraria releitura sem fim. */
  private readonly refreshed = new Set<string>();

  /** `true` só na primeira vez que este retrato aparece atrasado. */
  claimRefresh(key: string): boolean {
    if (this.refreshed.has(key)) return false;
    this.refreshed.add(key);
    return true;
  }

  async athletes(tournamentId: string, categoryId: string): Promise<KobAthlete[]> {
    const inscriptions = await listInscriptions(tournamentId);
    return inscriptions
      .filter((inscription) => inscription.categoryId === categoryId && isBracketEligible(inscription))
      .map((inscription) => ({
        id: inscription.teamId!,
        name: inscription.participants[0]?.name.trim() || inscription.teamName,
        photoUrl: inscription.participants[0]?.photoUrl ?? null,
      }));
  }

  buildSecondStage(params: KobBuildSecondStageParams): Promise<{ qualified: string[] }> {
    return kobBuildSecondStage(params);
  }

  buildFinal(params: KobBuildFinalParams): Promise<{ finalists: [string, string] }> {
    return kobBuildFinal(params);
  }
}
