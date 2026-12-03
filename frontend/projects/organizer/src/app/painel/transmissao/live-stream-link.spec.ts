import {
  isYoutubeVideoId,
  liveStreamShowsCourt,
  parseYoutubeLiveLink,
  tournamentLiveStreamFromBroadcastDoc,
  tournamentLiveStreamOf,
  youtubeEmbedUrl,
  youtubeWatchUrl,
} from '@nexago/live-stream';

/**
 * Lib compartilhada `@nexago/live-stream` (frontend/shared não tem runner próprio): o leitor do
 * link colado no painel e o espelho `liveStream` que o portal do atleta e `/t/:id` leem.
 */
describe('parseYoutubeLiveLink', () => {
  const ID = 'dQw4w9WgXcQ';

  for (const link of [
    `https://www.youtube.com/watch?v=${ID}`,
    `https://www.youtube.com/watch?v=${ID}&t=42s&feature=share`,
    `https://m.youtube.com/watch?v=${ID}`,
    `https://youtu.be/${ID}`,
    `https://youtu.be/${ID}?si=abc123`,
    `https://www.youtube.com/live/${ID}`,
    `https://www.youtube.com/live/${ID}?si=xyz`,
    `https://www.youtube.com/embed/${ID}`,
    `https://www.youtube-nocookie.com/embed/${ID}`,
    `https://www.youtube.com/shorts/${ID}`,
    `youtube.com/live/${ID}`,
    `http://youtu.be/${ID}`,
    `  https://youtu.be/${ID}  `,
    ID,
  ]) {
    it(`lê o id de ${link.trim()}`, () => {
      expect(parseYoutubeLiveLink(link)).toEqual({ ok: true, videoId: ID });
    });
  }

  it('vazio pede o link', () => {
    expect(parseYoutubeLiveLink('   ')).toEqual({ ok: false, error: 'Cole o link da live do YouTube.' });
  });

  it('link de outro site é recusado', () => {
    for (const link of ['https://vimeo.com/12345', 'https://twitch.tv/nexago', 'https://youtube.com.evil.io/live/' + ID]) {
      expect(parseYoutubeLiveLink(link)).toEqual({ ok: false, error: 'Esse link não é do YouTube.' });
    }
  });

  it('link do canal pede o link da transmissão', () => {
    for (const link of [
      'https://www.youtube.com/@nexago/live',
      'https://www.youtube.com/channel/UC123/live',
      'https://www.youtube.com/watch?v=curto',
      'https://www.youtube.com/playlist?list=PL123',
    ]) {
      const result = parseYoutubeLiveLink(link);
      expect(result.ok).toBeFalse();
      expect(result.ok ? '' : result.error).toContain('link da transmissão');
    }
  });

  it('texto qualquer não vira id', () => {
    expect(parseYoutubeLiveLink('javascript:alert(1)').ok).toBeFalse();
    expect(parseYoutubeLiveLink('a live começa às 14h').ok).toBeFalse();
  });
});

describe('youtubeEmbedUrl / youtubeWatchUrl', () => {
  it('player sem cookie, inline, sem vídeos sugeridos', () => {
    expect(youtubeEmbedUrl('dQw4w9WgXcQ')).toBe(
      'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?playsinline=1&rel=0',
    );
  });

  it('autoplay vem mudo', () => {
    expect(youtubeEmbedUrl('dQw4w9WgXcQ', { autoplay: true, mute: true })).toBe(
      'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?playsinline=1&rel=0&autoplay=1&mute=1',
    );
  });

  it('abrir no YouTube', () => {
    expect(youtubeWatchUrl('dQw4w9WgXcQ')).toBe('https://www.youtube.com/watch?v=dQw4w9WgXcQ');
  });

  it('isYoutubeVideoId', () => {
    expect(isYoutubeVideoId('dQw4w9WgXcQ')).toBeTrue();
    expect(isYoutubeVideoId('dQw4w9WgXc')).toBeFalse();
    expect(isYoutubeVideoId(42)).toBeFalse();
  });
});

describe('tournamentLiveStreamOf', () => {
  const startedAt = { toMillis: () => 1_700_000_000_000 };

  it('lê o espelho do torneio', () => {
    expect(
      tournamentLiveStreamOf({ liveStream: { provider: 'youtube', videoId: 'dQw4w9WgXcQ', courtId: ' q1 ', startedAt } }),
    ).toEqual({ provider: 'youtube', videoId: 'dQw4w9WgXcQ', courtId: 'q1', startedAtMs: 1_700_000_000_000 });
  });

  it('sem quadra e sem início', () => {
    expect(tournamentLiveStreamOf({ liveStream: { provider: 'youtube', videoId: 'dQw4w9WgXcQ' } })).toEqual({
      provider: 'youtube',
      videoId: 'dQw4w9WgXcQ',
      courtId: null,
      startedAtMs: null,
    });
  });

  it('sem live, ou fora do contrato, é null', () => {
    expect(tournamentLiveStreamOf(null)).toBeNull();
    expect(tournamentLiveStreamOf({})).toBeNull();
    expect(tournamentLiveStreamOf({ liveStream: null })).toBeNull();
    expect(tournamentLiveStreamOf({ liveStream: { provider: 'twitch', videoId: 'dQw4w9WgXcQ' } })).toBeNull();
    expect(tournamentLiveStreamOf({ liveStream: { provider: 'youtube', videoId: 'https://x' } })).toBeNull();
  });
});

describe('tournamentLiveStreamFromBroadcastDoc', () => {
  it('só a live no ar conta', () => {
    const doc = { provider: 'youtube', videoId: 'dQw4w9WgXcQ', status: 'live', courtId: 'q1' };
    expect(tournamentLiveStreamFromBroadcastDoc(doc)).toEqual({
      provider: 'youtube',
      videoId: 'dQw4w9WgXcQ',
      courtId: 'q1',
      startedAtMs: null,
    });
    expect(tournamentLiveStreamFromBroadcastDoc({ ...doc, status: 'ended' })).toBeNull();
    expect(tournamentLiveStreamFromBroadcastDoc(null)).toBeNull();
  });
});

describe('liveStreamShowsCourt', () => {
  const base = { provider: 'youtube' as const, videoId: 'dQw4w9WgXcQ', startedAtMs: null };

  it('live sem quadra mostra qualquer partida', () => {
    expect(liveStreamShowsCourt({ ...base, courtId: null }, 'q2')).toBeTrue();
    expect(liveStreamShowsCourt({ ...base, courtId: null }, null)).toBeTrue();
  });

  it('live presa a uma quadra só mostra as partidas dela', () => {
    expect(liveStreamShowsCourt({ ...base, courtId: 'q1' }, 'q1')).toBeTrue();
    expect(liveStreamShowsCourt({ ...base, courtId: 'q1' }, 'q2')).toBeFalse();
    expect(liveStreamShowsCourt({ ...base, courtId: 'q1' }, undefined)).toBeFalse();
  });

  it('sem live, nada', () => {
    expect(liveStreamShowsCourt(null, 'q1')).toBeFalse();
  });
});
