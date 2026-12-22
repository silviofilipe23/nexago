import { Injectable } from '@angular/core';
import { remindLadderScheduler } from '../data/ladders-repository';

/** A cobrança de data no servidor. Fica num serviço para a spec trocar por um falso sem
 *  Firebase, como o `EscadaImportarApi`. */
@Injectable({ providedIn: 'root' })
export class EscadaRodadaApi {
  remindScheduler(ladderId: string, groupId: string): Promise<{ remindedAtMs: number }> {
    return remindLadderScheduler(ladderId, groupId);
  }
}
