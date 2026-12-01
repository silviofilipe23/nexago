/**
 * Trilha da página do Open, sintetizada no navegador com Web Audio: não há arquivo de música.
 * Uma progressão de quatro acordes em laço, com camadas que entram conforme a `intensity`
 * (0 a 1) que a página tira da rolagem: só o colchão de sintetizador no começo, depois baixo,
 * bumbo, arpejo, chimbal e palma. O filtro abre junto, então a música "cresce" até as finais.
 *
 * O navegador só deixa o áudio começar depois de um gesto do visitante, por isso `start()` é
 * chamado no clique de "Entrar com som".
 */

const BPM = 98;
const STEP_SECONDS = 60 / BPM / 4;
const STEPS_PER_BAR = 16;
const LOOKAHEAD_SECONDS = 0.14;
const TICK_MS = 40;
const MASTER_LEVEL = 0.5;
const FADE_SECONDS = 0.6;

/** Lá menor, Fá, Dó, Sol: fundamental do baixo e as três notas do colchão, em Hz. */
const CHORDS: readonly { readonly bass: number; readonly notes: readonly number[] }[] = [
  { bass: 55.0, notes: [220.0, 261.63, 329.63] },
  { bass: 43.65, notes: [174.61, 220.0, 261.63] },
  { bass: 65.41, notes: [196.0, 261.63, 329.63] },
  { bass: 49.0, notes: [196.0, 246.94, 293.66] },
];

const BASS_STEPS: readonly number[] = [0, 6, 10];
const ARP_PATTERN: readonly number[] = [0, 1, 2, 1, 0, 2, 1, 2];

/** A partir de que intensidade cada camada entra. */
const LAYER = { bass: 0.14, kick: 0.3, arp: 0.42, hat: 0.55, clap: 0.7, fastHat: 0.86 } as const;

type AudioContextCtor = typeof AudioContext;

function audioContextCtor(): AudioContextCtor | null {
  const scope = window as unknown as { AudioContext?: AudioContextCtor; webkitAudioContext?: AudioContextCtor };
  return scope.AudioContext ?? scope.webkitAudioContext ?? null;
}

export class OpenAudio {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private tone: BiquadFilterNode | null = null;
  private echo: DelayNode | null = null;
  private noise: AudioBuffer | null = null;
  private timer: ReturnType<typeof setInterval> | null = null;
  private nextStepAt = 0;
  private step = 0;
  private intensity = 0;
  private muted = false;

  private readonly onVisibility = (): void => {
    if (!this.ctx) return;
    if (document.hidden) void this.ctx.suspend();
    else if (!this.muted) void this.ctx.resume();
  };

  /** Começa a tocar. Devolve `false` quando o navegador não tem Web Audio. */
  start(): boolean {
    if (this.ctx) return true;
    const Ctor = audioContextCtor();
    if (!Ctor) return false;

    const ctx = new Ctor();
    const master = ctx.createGain();
    const limiter = ctx.createDynamicsCompressor();
    const tone = ctx.createBiquadFilter();
    const echo = ctx.createDelay(1);
    const echoFeedback = ctx.createGain();

    master.gain.value = 0;
    tone.type = 'lowpass';
    tone.frequency.value = 500;
    tone.Q.value = 0.7;
    echo.delayTime.value = STEP_SECONDS * 3;
    echoFeedback.gain.value = 0.32;

    tone.connect(master);
    echo.connect(echoFeedback).connect(echo);
    echo.connect(master);
    master.connect(limiter).connect(ctx.destination);

    this.ctx = ctx;
    this.master = master;
    this.tone = tone;
    this.echo = echo;
    this.noise = this.makeNoise(ctx);
    this.nextStepAt = ctx.currentTime + 0.08;
    this.step = 0;

    master.gain.linearRampToValueAtTime(MASTER_LEVEL, ctx.currentTime + 2.4);
    this.timer = setInterval(() => this.schedule(), TICK_MS);
    document.addEventListener('visibilitychange', this.onVisibility);
    return true;
  }

  setMuted(muted: boolean): void {
    this.muted = muted;
    const { ctx, master } = this;
    if (!ctx || !master) return;
    if (!muted) void ctx.resume();
    master.gain.cancelScheduledValues(ctx.currentTime);
    master.gain.setTargetAtTime(muted ? 0 : MASTER_LEVEL, ctx.currentTime, FADE_SECONDS / 3);
  }

  /** Quanto da música está em cena, de 0 (só o colchão) a 1 (tudo). */
  setIntensity(value: number): void {
    this.intensity = Math.min(1, Math.max(0, value));
    if (!this.ctx || !this.tone) return;
    const cutoff = 420 + this.intensity * this.intensity * 6200;
    this.tone.frequency.setTargetAtTime(cutoff, this.ctx.currentTime, 0.25);
  }

  /** Estalos de faísca, para a entrada das finais. */
  spark(): void {
    const { ctx, master } = this;
    if (!ctx || !master || this.muted) return;
    const crackles = 26;
    for (let i = 0; i < crackles; i++) {
      const at = ctx.currentTime + Math.random() * 1.3;
      this.noiseHit(at, 0.03 + Math.random() * 0.05, 5200 + Math.random() * 4000, 0.09, master);
    }
  }

  dispose(): void {
    if (this.timer) clearInterval(this.timer);
    document.removeEventListener('visibilitychange', this.onVisibility);
    void this.ctx?.close();
    this.timer = null;
    this.ctx = null;
    this.master = null;
    this.tone = null;
    this.echo = null;
    this.noise = null;
  }

  /** Agenda, um pouco à frente do relógio do áudio, as semicolcheias que estão para tocar. */
  private schedule(): void {
    const ctx = this.ctx;
    if (!ctx || ctx.state !== 'running') return;
    // Aba que ficou parada: retoma do agora, em vez de despejar as notas atrasadas de uma vez.
    if (this.nextStepAt < ctx.currentTime - 0.2) this.nextStepAt = ctx.currentTime + 0.05;
    while (this.nextStepAt < ctx.currentTime + LOOKAHEAD_SECONDS) {
      this.playStep(this.step, this.nextStepAt);
      this.step = (this.step + 1) % (STEPS_PER_BAR * CHORDS.length);
      this.nextStepAt += STEP_SECONDS;
    }
  }

  private playStep(step: number, at: number): void {
    const { tone, master, echo } = this;
    if (!tone || !master || !echo) return;
    const beat = step % STEPS_PER_BAR;
    const chord = CHORDS[Math.floor(step / STEPS_PER_BAR)];
    const level = this.intensity;

    if (beat === 0) this.pad(chord.notes, at, tone);
    if (level >= LAYER.bass && BASS_STEPS.includes(beat)) this.bass(chord.bass, at, tone);
    if (level >= LAYER.kick && beat % 4 === 0) this.kick(at, master);
    if (level >= LAYER.arp && beat % 2 === 0) {
      const note = chord.notes[ARP_PATTERN[(beat / 2) % ARP_PATTERN.length]] * 2;
      this.pluck(note, at, tone, echo);
    }
    if (level >= LAYER.hat && beat % 4 === 2) this.noiseHit(at, 0.05, 7000, 0.11, master);
    if (level >= LAYER.fastHat && beat % 2 === 1) this.noiseHit(at, 0.03, 8500, 0.05, master);
    if (level >= LAYER.clap && beat % 8 === 4) this.noiseHit(at, 0.16, 1500, 0.22, master, 'bandpass');
  }

  /** Colchão: três notas, duas serras levemente desafinadas em cada, por um compasso. */
  private pad(notes: readonly number[], at: number, out: AudioNode): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const length = STEP_SECONDS * STEPS_PER_BAR;
    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0, at);
    gain.gain.linearRampToValueAtTime(0.085, at + length * 0.35);
    gain.gain.linearRampToValueAtTime(0, at + length + 0.5);
    gain.connect(out);
    for (const note of notes) {
      for (const detune of [-7, 7]) {
        const osc = ctx.createOscillator();
        osc.type = 'sawtooth';
        osc.frequency.value = note;
        osc.detune.value = detune;
        osc.connect(gain);
        osc.start(at);
        osc.stop(at + length + 0.6);
      }
    }
  }

  private bass(frequency: number, at: number, out: AudioNode): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.value = frequency;
    gain.gain.setValueAtTime(0.0001, at);
    gain.gain.exponentialRampToValueAtTime(0.42, at + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + STEP_SECONDS * 3.4);
    osc.connect(gain).connect(out);
    osc.start(at);
    osc.stop(at + STEP_SECONDS * 3.6);
  }

  private kick(at: number, out: AudioNode): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.frequency.setValueAtTime(150, at);
    osc.frequency.exponentialRampToValueAtTime(42, at + 0.13);
    gain.gain.setValueAtTime(0.85, at);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + 0.3);
    osc.connect(gain).connect(out);
    osc.start(at);
    osc.stop(at + 0.32);
  }

  private pluck(frequency: number, at: number, out: AudioNode, send: AudioNode): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.value = frequency;
    gain.gain.setValueAtTime(0.0001, at);
    gain.gain.exponentialRampToValueAtTime(0.12, at + 0.008);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + 0.24);
    osc.connect(gain);
    gain.connect(out);
    gain.connect(send);
    osc.start(at);
    osc.stop(at + 0.26);
  }

  /** Um golpe de ruído filtrado: chimbal, palma e faísca são o mesmo som com outro filtro. */
  private noiseHit(
    at: number,
    length: number,
    frequency: number,
    level: number,
    out: AudioNode,
    type: BiquadFilterType = 'highpass',
  ): void {
    const ctx = this.ctx;
    if (!ctx || !this.noise) return;
    const source = ctx.createBufferSource();
    const filter = ctx.createBiquadFilter();
    const gain = ctx.createGain();
    source.buffer = this.noise;
    filter.type = type;
    filter.frequency.value = frequency;
    gain.gain.setValueAtTime(level, at);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + length);
    source.connect(filter).connect(gain).connect(out);
    source.start(at, Math.random() * 0.5, length + 0.02);
  }

  private makeNoise(ctx: AudioContext): AudioBuffer {
    const buffer = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
    return buffer;
  }
}
