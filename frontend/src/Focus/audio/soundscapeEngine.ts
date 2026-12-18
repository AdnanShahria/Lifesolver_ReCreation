/**
 * Zero-Bandwidth Procedural Multi-Layer Soundscape Engine using Web Audio API.
 * Runs 100% locally in the browser (offline-capable, zero network streaming).
 */

export type SoundLayerId =
  | 'ambient_pad'
  | 'zen_drone'
  | 'rain'
  | 'stream'
  | 'fireplace'
  | 'wind'
  | 'brown_noise'
  | 'pink_noise'
  | 'white_noise'
  | 'binaural_gamma'
  | 'binaural_beta'
  | 'binaural_alpha';

export interface SoundLayerMeta {
  id: SoundLayerId;
  name: string;
  subtitle: string;
  category: 'sanctuary' | 'nature' | 'noise' | 'binaural';
}

export interface StudySoundPreset {
  id: string;
  name: string;
  subtitle: string;
  mix: Partial<Record<SoundLayerId, number>>;
}

export const SOUND_LAYERS: SoundLayerMeta[] = [
  { id: 'ambient_pad', name: 'Warm Lo-Fi Study Pad', subtitle: 'Soft major-7th breathing chord', category: 'sanctuary' },
  { id: 'zen_drone', name: 'Tibetan Singing Bowl', subtitle: 'Calm 432Hz meditative resonance', category: 'sanctuary' },
  { id: 'rain', name: 'Midnight Rain', subtitle: 'Filtered rainfall ambience', category: 'nature' },
  { id: 'stream', name: 'Forest Brook', subtitle: 'Gentle flowing creek acoustics', category: 'nature' },
  { id: 'fireplace', name: 'Cozy Hearth', subtitle: 'Warm cabin warmth & soft embers', category: 'nature' },
  { id: 'wind', name: 'Alpine Wind', subtitle: 'Slow breathing air current', category: 'nature' },
  { id: 'brown_noise', name: 'Deep Brown Noise', subtitle: 'Warm low-frequency blanket', category: 'noise' },
  { id: 'pink_noise', name: 'Balanced Pink Noise', subtitle: 'Smooth acoustic masking', category: 'noise' },
  { id: 'white_noise', name: 'Crisp White Noise', subtitle: 'Full-spectrum isolation', category: 'noise' },
  { id: 'binaural_gamma', name: '40Hz Gamma Focus', subtitle: 'High-clarity cognitive bind', category: 'binaural' },
  { id: 'binaural_beta', name: '14Hz Beta Flow', subtitle: 'Alert analytical focus', category: 'binaural' },
  { id: 'binaural_alpha', name: '10Hz Alpha Calm', subtitle: 'Relaxed creative flow', category: 'binaural' },
];

export const STUDY_SOUND_PRESETS: StudySoundPreset[] = [
  {
    id: 'deep_sanctuary',
    name: 'Deep Sanctuary',
    subtitle: 'Warm study pad + gentle rain',
    mix: { ambient_pad: 0.55, rain: 0.45 },
  },
  {
    id: 'night_library',
    name: 'Night Library',
    subtitle: 'Cozy fireplace + warm brown noise',
    mix: { fireplace: 0.55, brown_noise: 0.35 },
  },
  {
    id: 'zen_clarity',
    name: 'Zen Clarity',
    subtitle: 'Singing bowl + forest brook',
    mix: { zen_drone: 0.45, stream: 0.45 },
  },
  {
    id: 'gamma_recall',
    name: '40Hz Gamma',
    subtitle: 'Memory & cognitive recall boost',
    mix: { binaural_gamma: 0.45, pink_noise: 0.3 },
  },
  {
    id: 'alpha_calm',
    name: 'Alpha Calm',
    subtitle: '10Hz alpha waves + alpine breeze',
    mix: { binaural_alpha: 0.4, wind: 0.38, ambient_pad: 0.25 },
  },
  {
    id: 'silent',
    name: 'Silent',
    subtitle: 'Pure quiet focus',
    mix: {},
  },
];

interface ActiveLayer {
  stop: () => void;
  gain: GainNode;
}

class SoundscapeEngine {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private layers = new Map<SoundLayerId, ActiveLayer>();
  private volumes: Record<string, number> = {};
  private muted = false;

  private ensureContext(): AudioContext | null {
    if (typeof window === 'undefined') return null;
    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!AudioCtx) return null;
    if (!this.ctx) {
      this.ctx = new AudioCtx();
      this.masterGain = this.ctx.createGain();
      this.masterGain.gain.value = this.muted ? 0 : 0.85;
      this.masterGain.connect(this.ctx.destination);
    }
    if (this.ctx.state === 'suspended') {
      void this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }

  private createNoiseBuffer(ctx: AudioContext, kind: 'white' | 'pink' | 'brown' | 'ember'): AudioBuffer {
    const length = ctx.sampleRate * 4;
    const buffer = ctx.createBuffer(2, length, ctx.sampleRate);

    for (let ch = 0; ch < 2; ch++) {
      const out = buffer.getChannelData(ch);
      if (kind === 'white') {
        for (let i = 0; i < length; i++) {
          out[i] = (Math.random() * 2 - 1) * 0.22;
        }
      } else if (kind === 'pink') {
        let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
        for (let i = 0; i < length; i++) {
          const white = Math.random() * 2 - 1;
          b0 = 0.99886 * b0 + white * 0.0555179;
          b1 = 0.99332 * b1 + white * 0.0750759;
          b2 = 0.96900 * b2 + white * 0.1538520;
          b3 = 0.86650 * b3 + white * 0.3104856;
          b4 = 0.55000 * b4 + white * 0.5329522;
          b5 = -0.7616 * b5 - white * 0.0168980;
          out[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.05;
          b6 = white * 0.115926;
        }
      } else if (kind === 'ember') {
        let lastOut = 0;
        for (let i = 0; i < length; i++) {
          const white = Math.random() * 2 - 1;
          lastOut = (lastOut + 0.025 * white) / 1.025;
          const crackle = Math.random() > 0.9988 ? (Math.random() * 2 - 1) * 0.38 : 0;
          out[i] = lastOut * 1.15 + crackle;
        }
      } else {
        let lastOut = 0;
        for (let i = 0; i < length; i++) {
          const white = Math.random() * 2 - 1;
          lastOut = (lastOut + 0.02 * white) / 1.02;
          out[i] = lastOut * 1.4;
        }
      }
    }
    return buffer;
  }

  private startLayer(id: SoundLayerId, initialVolume: number) {
    const ctx = this.ensureContext();
    if (!ctx || !this.masterGain) return;

    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.0001, ctx.currentTime);
    gain.gain.linearRampToValueAtTime(initialVolume, ctx.currentTime + 0.35);
    gain.connect(this.masterGain);

    const stopCallbacks: Array<() => void> = [];

    if (id === 'ambient_pad') {
      // Warm major-7th harmonic pad (C3, G3, B3, E4) with slow breathing filter
      const notes = [130.81, 196.0, 246.94, 329.63];
      const filter = ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.value = 520;
      filter.Q.value = 0.8;

      const lfo = ctx.createOscillator();
      lfo.frequency.value = 0.09;
      const lfoGain = ctx.createGain();
      lfoGain.gain.value = 210;
      lfo.connect(lfoGain);
      lfoGain.connect(filter.frequency);

      const subGain = ctx.createGain();
      subGain.gain.value = 0.11;
      filter.connect(subGain);
      subGain.connect(gain);

      const oscs: OscillatorNode[] = [];
      notes.forEach((freq, i) => {
        const osc = ctx.createOscillator();
        osc.type = i % 2 === 0 ? 'sine' : 'triangle';
        osc.frequency.value = freq;
        osc.detune.value = (i - 1.5) * 4;
        osc.connect(filter);
        osc.start();
        oscs.push(osc);
      });
      lfo.start();
      stopCallbacks.push(() => {
        oscs.forEach((o) => o.stop());
        lfo.stop();
      });
    } else if (id === 'zen_drone') {
      // Tibetan singing bowl harmonic shimmer (216Hz, 432Hz, 648Hz)
      const harmonics = [
        { freq: 216, vol: 0.14 },
        { freq: 432, vol: 0.09 },
        { freq: 648, vol: 0.035 },
      ];
      const shimmerLfo = ctx.createOscillator();
      shimmerLfo.frequency.value = 0.14;
      const shimmerGain = ctx.createGain();
      shimmerGain.gain.value = 0.04;

      const bus = ctx.createGain();
      bus.gain.value = 0.7;
      shimmerLfo.connect(shimmerGain);
      shimmerGain.connect(bus.gain);
      bus.connect(gain);

      const oscs: OscillatorNode[] = [];
      harmonics.forEach((h, idx) => {
        const osc = ctx.createOscillator();
        const g = ctx.createGain();
        osc.type = 'sine';
        osc.frequency.value = h.freq;
        osc.detune.value = idx * 2.5;
        g.gain.value = h.vol;
        osc.connect(g);
        g.connect(bus);
        osc.start();
        oscs.push(osc);
      });
      shimmerLfo.start();
      stopCallbacks.push(() => {
        oscs.forEach((o) => o.stop());
        shimmerLfo.stop();
      });
    } else if (id === 'brown_noise' || id === 'pink_noise' || id === 'white_noise') {
      const kind = id === 'brown_noise' ? 'brown' : id === 'pink_noise' ? 'pink' : 'white';
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, kind);
      src.loop = true;
      src.connect(gain);
      src.start();
      stopCallbacks.push(() => src.stop());
    } else if (id === 'rain') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'pink');
      src.loop = true;

      const highpass = ctx.createBiquadFilter();
      highpass.type = 'highpass';
      highpass.frequency.value = 650;

      const lowpass = ctx.createBiquadFilter();
      lowpass.type = 'lowpass';
      lowpass.frequency.value = 3800;

      const lfo = ctx.createOscillator();
      lfo.frequency.value = 0.16;
      const lfoGain = ctx.createGain();
      lfoGain.gain.value = 480;
      lfo.connect(lfoGain);
      lfoGain.connect(lowpass.frequency);

      src.connect(highpass);
      highpass.connect(lowpass);
      lowpass.connect(gain);

      src.start();
      lfo.start();
      stopCallbacks.push(() => {
        src.stop();
        lfo.stop();
      });
    } else if (id === 'stream') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'pink');
      src.loop = true;

      const bandpass = ctx.createBiquadFilter();
      bandpass.type = 'bandpass';
      bandpass.frequency.value = 980;
      bandpass.Q.value = 0.9;

      const lfo = ctx.createOscillator();
      lfo.frequency.value = 0.25;
      const lfoGain = ctx.createGain();
      lfoGain.gain.value = 320;
      lfo.connect(lfoGain);
      lfoGain.connect(bandpass.frequency);

      src.connect(bandpass);
      bandpass.connect(gain);
      src.start();
      lfo.start();
      stopCallbacks.push(() => {
        src.stop();
        lfo.stop();
      });
    } else if (id === 'fireplace') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'ember');
      src.loop = true;

      const lowpass = ctx.createBiquadFilter();
      lowpass.type = 'lowpass';
      lowpass.frequency.value = 1450;

      src.connect(lowpass);
      lowpass.connect(gain);
      src.start();
      stopCallbacks.push(() => src.stop());
    } else if (id === 'wind') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'brown');
      src.loop = true;

      const filter = ctx.createBiquadFilter();
      filter.type = 'bandpass';
      filter.frequency.value = 460;
      filter.Q.value = 1.9;

      const lfo = ctx.createOscillator();
      lfo.frequency.value = 0.08;
      const lfoGain = ctx.createGain();
      lfoGain.gain.value = 260;
      lfo.connect(lfoGain);
      lfoGain.connect(filter.frequency);

      src.connect(filter);
      filter.connect(gain);
      src.start();
      lfo.start();
      stopCallbacks.push(() => {
        src.stop();
        lfo.stop();
      });
    } else {
      // Binaural beats (Left carrier 200Hz, Right carrier 200Hz + beatHz)
      const beatHz = id === 'binaural_gamma' ? 40 : id === 'binaural_beta' ? 14 : 10;
      const oscL = ctx.createOscillator();
      const oscR = ctx.createOscillator();
      const panL = ctx.createStereoPanner();
      const panR = ctx.createStereoPanner();
      const subGain = ctx.createGain();
      subGain.gain.value = 0.16;

      oscL.type = 'sine';
      oscR.type = 'sine';
      oscL.frequency.value = 200;
      oscR.frequency.value = 200 + beatHz;
      panL.pan.value = -1;
      panR.pan.value = 1;

      oscL.connect(panL);
      oscR.connect(panR);
      panL.connect(subGain);
      panR.connect(subGain);
      subGain.connect(gain);

      oscL.start();
      oscR.start();
      stopCallbacks.push(() => {
        oscL.stop();
        oscR.stop();
      });
    }

    this.layers.set(id, {
      gain,
      stop: () => {
        stopCallbacks.forEach((fn) => {
          try {
            fn();
          } catch {
            // Already stopped
          }
        });
      },
    });
  }

  setLayerVolume(id: SoundLayerId, volume: number) {
    const clamped = Math.min(1, Math.max(0, volume));
    this.volumes[id] = clamped;

    const existing = this.layers.get(id);
    if (clamped <= 0.01) {
      if (existing && this.ctx) {
        const now = this.ctx.currentTime;
        existing.gain.gain.linearRampToValueAtTime(0.0001, now + 0.15);
        setTimeout(() => {
          existing.stop();
          this.layers.delete(id);
        }, 180);
      }
      return;
    }

    if (existing && this.ctx) {
      existing.gain.gain.setTargetAtTime(clamped * 0.55, this.ctx.currentTime, 0.06);
    } else {
      this.startLayer(id, clamped * 0.55);
    }
  }

  applyMix(mix: Record<string, number>) {
    SOUND_LAYERS.forEach((layer) => {
      const vol = mix[layer.id] ?? 0;
      this.setLayerVolume(layer.id, vol);
    });
  }

  setMuted(muted: boolean) {
    this.muted = muted;
    if (this.masterGain && this.ctx) {
      this.masterGain.gain.setTargetAtTime(muted ? 0 : 0.85, this.ctx.currentTime, 0.05);
    }
  }

  isMuted(): boolean {
    return this.muted;
  }

  getActiveLayerCount(): number {
    return Object.values(this.volumes).filter((v) => v > 0.01).length;
  }

  stopAll() {
    for (const [, layer] of this.layers) {
      layer.stop();
    }
    this.layers.clear();
    this.volumes = {};
  }
}

export const soundscapeEngine = new SoundscapeEngine();
