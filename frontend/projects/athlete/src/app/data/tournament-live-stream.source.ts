import { Injectable } from '@angular/core';
import { doc, onSnapshot, type Unsubscribe } from 'firebase/firestore';
import { tournamentLiveStreamFromBroadcastDoc, type TournamentLiveStream } from '@nexago/live-stream';
import { athleteFirestore } from './firestore';

/**
 * Live do YouTube do torneio (`tournaments/{id}/broadcast/stream`, leitura pública). O portal
 * escuta este doc, e não o do torneio, porque o doc do torneio muda a cada ponto marcado
 * (`liveMatchesNow`) e o store o lê uma vez só. Existe como classe para o `TournamentLiveStore`
 * ser testável sem Firestore. Erro de leitura vira "sem live": a página segue sem o player.
 */
@Injectable({ providedIn: 'root' })
export class TournamentLiveStreamSource {
  watch(tournamentId: string, onChange: (stream: TournamentLiveStream | null) => void): Unsubscribe {
    const db = athleteFirestore();
    if (!db) return () => undefined;
    return onSnapshot(
      doc(db, 'tournaments', tournamentId, 'broadcast', 'stream'),
      (snap) => onChange(tournamentLiveStreamFromBroadcastDoc(snap.exists() ? snap.data() : null)),
      () => onChange(null),
    );
  }
}
