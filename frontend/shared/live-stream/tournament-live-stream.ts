import { isYoutubeVideoId } from './youtube-link';

/**
 * Live do torneio como o app e os portais leem: o espelho `liveStream` que a CF
 * `onTournamentLiveStreamWritten` grava no doc do torneio. Ausente = sem live no ar.
 */
export interface TournamentLiveStream {
  provider: 'youtube';
  videoId: string;
  /** Quadra transmitida; `null` = a transmissão não está presa a uma quadra. */
  courtId: string | null;
  startedAtMs: number | null;
}

function millisOf(value: unknown): number | null {
  if (value && typeof value === 'object' && 'toMillis' in value) {
    const toMillis = (value as { toMillis: unknown }).toMillis;
    if (typeof toMillis === 'function') return (toMillis as () => number).call(value);
  }
  return null;
}

/** Lê `tournament.liveStream`; qualquer coisa fora do contrato vira "sem live". */
export function tournamentLiveStreamOf(tournament: unknown): TournamentLiveStream | null {
  if (!tournament || typeof tournament !== 'object') return null;
  const raw = (tournament as { liveStream?: unknown }).liveStream;
  if (!raw || typeof raw !== 'object') return null;
  const data = raw as Record<string, unknown>;
  if (data['provider'] !== 'youtube' || !isYoutubeVideoId(data['videoId'])) return null;
  const courtId = typeof data['courtId'] === 'string' ? data['courtId'].trim() : '';
  return {
    provider: 'youtube',
    videoId: data['videoId'],
    courtId: courtId || null,
    startedAtMs: millisOf(data['startedAt']),
  };
}

/**
 * Lê o doc do painel (`tournaments/{id}/broadcast/stream`) direto — para quem não escuta o doc
 * do torneio (o portal do atleta lê o torneio uma vez só). Só `status: 'live'` conta.
 */
export function tournamentLiveStreamFromBroadcastDoc(raw: unknown): TournamentLiveStream | null {
  if (!raw || typeof raw !== 'object') return null;
  if ((raw as { status?: unknown }).status !== 'live') return null;
  return tournamentLiveStreamOf({ liveStream: raw });
}

/**
 * A live mostra esta partida? Transmissão sem quadra vale pro torneio inteiro; com quadra, só
 * para o que está nela — senão a tela de um jogo da Quadra 2 tocaria o vídeo da Quadra 1.
 */
export function liveStreamShowsCourt(
  stream: TournamentLiveStream | null,
  courtId: string | null | undefined,
): boolean {
  if (!stream) return false;
  if (!stream.courtId) return true;
  return (courtId ?? '').trim() === stream.courtId;
}
