export class SoundEngine {
  constructor() {
    this.ctx = null;
    this.muted = false;
    this.bgmOn = false;
    this.bgmTimer = null;
    this.bgmStep = 0;
  }

  ensure() {
    if (!this.ctx && typeof window !== 'undefined') {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (AudioCtx) {
        this.ctx = new AudioCtx();
      }
    }
    if (this.ctx && this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.muted ? null : this.ctx;
  }

  toggleMute() {
    this.muted = !this.muted;
    return this.muted;
  }

  toggleBgm() {
    this.bgmOn = !this.bgmOn;
    if (this.bgmOn) {
      this.ensure();
      this.startBgmLoop();
    } else if (this.bgmTimer) {
      clearInterval(this.bgmTimer);
      this.bgmTimer = null;
    }
    return this.bgmOn;
  }

  startBgmLoop() {
    if (this.bgmTimer) clearInterval(this.bgmTimer);
    // Warm cozy C-major pentatonic harp/kalimba pattern
    const notes = [261.63, 329.63, 392.0, 523.25, 440.0, 392.0, 329.63, 293.66];
    this.bgmTimer = setInterval(() => {
      if (!this.bgmOn || this.muted) return;
      const freq = notes[this.bgmStep % notes.length];
      this.bgmStep++;
      this.tone(freq, 0.42, 'sine', 0.025, null, 0);
      if (this.bgmStep % 4 === 1) {
        this.tone(freq * 0.5, 0.65, 'triangle', 0.02, null, 0);
      }
    }, 460);
  }

  tone(freq, dur = 0.1, type = 'sine', vol = 0.08, slideTo = null, delay = 0) {
    const ctx = this.ensure();
    if (!ctx) return;

    const start = ctx.currentTime + delay;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();

    osc.type = type;
    osc.frequency.setValueAtTime(freq, start);
    if (slideTo) {
      osc.frequency.exponentialRampToValueAtTime(Math.max(20, slideTo), start + dur);
    }

    gain.gain.setValueAtTime(0.0001, start);
    gain.gain.linearRampToValueAtTime(vol, start + 0.012);
    gain.gain.exponentialRampToValueAtTime(0.0001, start + dur);

    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(start);
    osc.stop(start + dur + 0.02);
  }

  playBuild() {
    this.tone(240, 0.09, 'triangle', 0.11, 340, 0);
    this.tone(480, 0.11, 'sine', 0.08, 560, 0.05);
  }

  playUpgrade() {
    this.tone(440, 0.1, 'triangle', 0.09, null, 0);
    this.tone(554, 0.1, 'triangle', 0.09, null, 0.06);
    this.tone(659, 0.16, 'sine', 0.11, 880, 0.12);
  }

  playMechanism() {
    // Resonant Monument Valley stone-marimba harmonic chord
    this.tone(392.0, 0.16, 'triangle', 0.1, 392.0, 0);
    this.tone(587.33, 0.22, 'sine', 0.09, null, 0.055);
    this.tone(783.99, 0.28, 'sine', 0.08, null, 0.11);
  }

  playBlessing() {
    this.tone(523.25, 0.12, 'sine', 0.09, null, 0);
    this.tone(659.25, 0.12, 'sine', 0.09, null, 0.07);
    this.tone(783.99, 0.14, 'sine', 0.1, null, 0.14);
    this.tone(1046.5, 0.25, 'triangle', 0.11, 1318.5, 0.21);
  }

  playCoin() {
    this.tone(784, 0.07, 'sine', 0.07, 1046, 0);
    this.tone(1174, 0.11, 'sine', 0.06, null, 0.045);
  }

  playError() {
    this.tone(180, 0.14, 'sawtooth', 0.06, 120, 0);
  }

  playArrow() {
    this.tone(560, 0.06, 'triangle', 0.045, 220, 0);
  }

  playMortar() {
    this.tone(135, 0.22, 'sawtooth', 0.09, 42, 0);
    this.tone(90, 0.26, 'triangle', 0.11, 32, 0.02);
  }

  playFrost() {
    this.tone(920, 0.1, 'sine', 0.045, 1320, 0);
  }

  playStarfall() {
    this.tone(660, 0.18, 'sawtooth', 0.1, 140, 0);
    this.tone(190, 0.35, 'triangle', 0.14, 48, 0.04);
    this.tone(1046, 0.22, 'sine', 0.08, 523, 0.02);
  }

  playNightStart() {
    this.tone(220, 0.25, 'sawtooth', 0.07, 196, 0);
    this.tone(164.8, 0.38, 'triangle', 0.09, 146.8, 0.15);
  }

  playDawn() {
    this.tone(523.25, 0.14, 'triangle', 0.08, null, 0);
    this.tone(659.25, 0.14, 'triangle', 0.08, null, 0.09);
    this.tone(783.99, 0.16, 'triangle', 0.09, null, 0.18);
    this.tone(1046.5, 0.28, 'sine', 0.1, null, 0.27);
  }
}
