import { doc, onSnapshot, serverTimestamp, setDoc, type Timestamp, type Unsubscribe } from 'firebase/firestore';
import { isYoutubeVideoId } from '@nexago/live-stream';
import { organizerFirestore } from './firestore';

/**
 * `tournaments/{id}/broadcast/stream` — a live do YouTube que o app e o portal embutem. O painel
 * grava; a CF `onTournamentLiveStreamWritten` espelha em `tournaments/{id}.liveStream` e manda o
 * push "Começou a transmissão". Rules: gestão + Mídia, só o id do vídeo (nunca a URL).
 */
export type LiveStreamStatus = 'live' | 'ended';

export interface LiveStreamState {
  videoId: string;
  status: LiveStreamStatus;
  /** Quadra transmitida; `null` = o torneio inteiro (o app mostra o vídeo em qualquer partida). */
  courtId: string | null;
  startedAtMs: number | null;
}

/** O que o painel manda gravar. `startedAt` só muda quando a live entra no ar. */
export interface LiveStreamWrite {
  videoId: string;
  status: LiveStreamStatus;
  courtId: string | null;
}

function liveStreamDoc(tournamentId: string) {
  return doc(organizerFirestore(), 'tournaments', tournamentId, 'broadcast', 'stream');
}

export function liveStreamFromRaw(raw: unknown): LiveStreamState | null {
  if (!raw || typeof raw !== 'object') return null;
  const data = raw as Record<string, unknown>;
  if (data['provider'] !== 'youtube' || !isYoutubeVideoId(data['videoId'])) return null;
  const status: LiveStreamStatus = data['status'] === 'live' ? 'live' : 'ended';
  const courtId = typeof data['courtId'] === 'string' && data['courtId'].trim() ? data['courtId'].trim() : null;
  const startedAt = data['startedAt'] as Timestamp | null | undefined;
  return {
    videoId: data['videoId'],
    status,
    courtId,
    startedAtMs: startedAt && typeof startedAt.toMillis === 'function' ? startedAt.toMillis() : null,
  };
}

export function watchLiveStream(
  tournamentId: string,
  onChange: (state: LiveStreamState | null) => void,
  onError?: (error: unknown) => void,
): Unsubscribe {
  return onSnapshot(
    liveStreamDoc(tournamentId),
    // `estimate`: logo depois do "Pôr no ar" o `startedAt` ainda está pendente no servidor; sem
    // estimativa ele chega `null`, e um "Atualizar" rápido gravaria o início como vazio.
    (snap) => onChange(liveStreamFromRaw(snap.exists() ? snap.data({ serverTimestamps: 'estimate' }) : null)),
    (err) => onError?.(err),
  );
}

/**
 * Grava o doc INTEIRO (sem merge): as rules validam a forma completa, e um campo velho não fica
 * para trás. `previous` decide o `startedAt`: entrar no ar carimba agora; trocar link ou quadra
 * com a live no ar mantém o início; encerrar guarda o início pra o histórico do painel.
 */
export function saveLiveStream(
  tournamentId: string,
  next: LiveStreamWrite,
  previous: LiveStreamState | null,
  uid: string,
): Promise<void> {
  const wasLive = previous?.status === 'live';
  const keepStart = wasLive && previous?.startedAtMs != null;
  return setDoc(liveStreamDoc(tournamentId), {
    provider: 'youtube',
    videoId: next.videoId,
    status: next.status,
    courtId: next.courtId,
    startedAt: next.status === 'live' && !wasLive ? serverTimestamp() : keepStart ? new Date(previous!.startedAtMs!) : null,
    updatedAt: serverTimestamp(),
    updatedBy: uid,
  });
}
