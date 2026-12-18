/**
 * Ranking Escada: entrega dos avisos.
 *
 * Os `*Core` devolvem a lista de avisos e o wrapper entrega depois de gravar,
 * para o teste não depender de FCM. Sem `url` por enquanto: o app ainda não
 * tem a tela do ranking, e o app navega para `url` como está (rota
 * inexistente vira tela de erro). Ver notificação `url` × `webUrl`.
 */
import * as logger from "firebase-functions/logger";
import {deliverNotificationToUser} from "../notification-delivery";

export interface LadderNotification {
  readonly userId: string;
  readonly type: string;
  readonly title: string;
  readonly body: string;
  readonly data: Record<string, string>;
}

export async function deliverLadderNotifications(notifications: readonly LadderNotification[]): Promise<void> {
  for (const n of notifications) {
    if (!n.userId) continue;
    try {
      await deliverNotificationToUser({...n, data: {...n.data}});
    } catch (error) {
      logger.error("ladder: falha ao notificar", {userId: n.userId, type: n.type, error});
    }
  }
}
