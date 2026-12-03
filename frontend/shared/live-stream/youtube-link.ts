/**
 * Link da live do YouTube colado no painel → id do vídeo. Só o id sai daqui (as rules recusam
 * qualquer outra coisa): o player é montado por `youtubeEmbedUrl`, então nenhum endereço colado
 * vira iframe. O app Flutter não lê links: recebe só o id pelo espelho `liveStream` do torneio.
 */

const VIDEO_ID = /^[A-Za-z0-9_-]{11}$/;
const ID_PATH_PREFIXES = ['live', 'embed', 'shorts', 'v'];

export type YoutubeLinkResult =
  | { ok: true; videoId: string }
  | { ok: false; error: string };

function hostIs(host: string, domain: string): boolean {
  return host === domain || host.endsWith(`.${domain}`);
}

function toUrl(input: string): URL | null {
  // Quem copia da barra do celular às vezes cola sem o esquema ("youtube.com/live/…").
  const withScheme = /^[a-z]+:\/\//i.test(input) ? input : `https://${input}`;
  try {
    const url = new URL(withScheme);
    return url.protocol === 'https:' || url.protocol === 'http:' ? url : null;
  } catch {
    return null;
  }
}

function idFromUrl(url: URL): string | null {
  const host = url.hostname.toLowerCase();
  const parts = url.pathname.split('/').filter(Boolean);
  if (host === 'youtu.be') return parts[0] ?? null;
  if (!hostIs(host, 'youtube.com') && !hostIs(host, 'youtube-nocookie.com')) return null;
  if (parts[0] === 'watch') return url.searchParams.get('v');
  if (ID_PATH_PREFIXES.includes(parts[0] ?? '')) return parts[1] ?? null;
  return null;
}

function isYoutubeHost(url: URL): boolean {
  const host = url.hostname.toLowerCase();
  return host === 'youtu.be' || hostIs(host, 'youtube.com') || hostIs(host, 'youtube-nocookie.com');
}

/** Aceita o link da live (watch, youtu.be, /live/, /embed/, /shorts/) ou o id puro. */
export function parseYoutubeLiveLink(raw: string): YoutubeLinkResult {
  const input = raw.trim();
  if (!input) return { ok: false, error: 'Cole o link da live do YouTube.' };
  if (VIDEO_ID.test(input)) return { ok: true, videoId: input };

  const url = toUrl(input);
  if (!url || !isYoutubeHost(url)) {
    return { ok: false, error: 'Esse link não é do YouTube.' };
  }
  const id = idFromUrl(url);
  if (id && VIDEO_ID.test(id)) return { ok: true, videoId: id };
  // Link do canal (`/@canal/live`, `/channel/…`) aponta pra "a live que estiver no ar", que o
  // YouTube não deixa embutir: precisa do link da transmissão em si.
  return {
    ok: false,
    error: 'Use o link da transmissão (ex.: youtube.com/live/…), não o do canal.',
  };
}

export interface YoutubeEmbedOptions {
  autoplay?: boolean;
  mute?: boolean;
}

/**
 * Endereço do player. `youtube-nocookie` não grava cookie de rastreio antes do play, e
 * `playsinline` impede o iPhone de abrir o vídeo em tela cheia sozinho.
 */
export function youtubeEmbedUrl(videoId: string, options: YoutubeEmbedOptions = {}): string {
  const params = new URLSearchParams({ playsinline: '1', rel: '0' });
  if (options.autoplay) params.set('autoplay', '1');
  if (options.mute) params.set('mute', '1');
  return `https://www.youtube-nocookie.com/embed/${encodeURIComponent(videoId)}?${params.toString()}`;
}

/** Abrir no app/site do YouTube (fallback quando o player embutido falha). */
export function youtubeWatchUrl(videoId: string): string {
  return `https://www.youtube.com/watch?v=${encodeURIComponent(videoId)}`;
}

export function isYoutubeVideoId(value: unknown): value is string {
  return typeof value === 'string' && VIDEO_ID.test(value);
}
