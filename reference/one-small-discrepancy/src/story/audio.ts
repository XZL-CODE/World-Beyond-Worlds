/**
 * 声音全部现场合成：海、风、一条永远在下降却从不变低的音（Shepard–Risset），
 * 以及指出差别时的一声磬。第一次手势之后才启动。
 */
/** 声部数。相邻两条正好差八度，首尾相接才听不出来 */
const VOICES = 8;
const PERIOD = 46;

export class Sound {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private sea: { gain: GainNode; tone: BiquadFilterNode } | null = null;
  private wind: { gain: GainNode; tone: BiquadFilterNode } | null = null;
  private drone: { osc: OscillatorNode; gain: GainNode }[] = [];
  private droneBus: GainNode | null = null;
  private phase = 0;
  private hall: ConvolverNode | null = null;
  on = false;

  async toggle(): Promise<boolean> {
    if (!this.ctx) this.build();
    const { ctx, master } = this;
    if (!ctx || !master) return false;
    this.on = !this.on;
    if (this.on) await ctx.resume();
    master.gain.cancelScheduledValues(ctx.currentTime);
    master.gain.setTargetAtTime(this.on ? 0.85 : 0, ctx.currentTime, 0.5);
    return this.on;
  }

  private noise(ctx: AudioContext, seconds: number): AudioBuffer {
    const b = ctx.createBuffer(2, ctx.sampleRate * seconds, ctx.sampleRate);
    for (let c = 0; c < 2; c++) {
      const d = b.getChannelData(c);
      let low = 0;
      for (let i = 0; i < d.length; i++) {
        low = low * 0.985 + (Math.random() * 2 - 1) * 0.12;
        d[i] = low;
      }
      // 首尾相接处交叉淡化，循环听不出接缝
      const n = Math.floor(ctx.sampleRate * 0.5);
      for (let i = 0; i < n; i++) {
        const k = i / n;
        d[i] = d[i] * Math.sqrt(k) + d[d.length - n + i] * Math.sqrt(1 - k);
      }
    }
    return b;
  }

  private build(): void {
    const Ctx = window.AudioContext;
    if (!Ctx) return;
    const ctx = new Ctx();
    this.ctx = ctx;
    const master = ctx.createGain();
    master.gain.value = 0;
    const limit = ctx.createDynamicsCompressor();
    master.connect(limit).connect(ctx.destination);
    this.master = master;

    const hall = ctx.createConvolver();
    const ir = ctx.createBuffer(2, ctx.sampleRate * 3.2, ctx.sampleRate);
    for (let c = 0; c < 2; c++) {
      const d = ir.getChannelData(c);
      for (let i = 0; i < d.length; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / d.length, 3.2);
    }
    hall.buffer = ir;
    const wet = ctx.createGain();
    wet.gain.value = 0.35;
    hall.connect(wet).connect(master);
    this.hall = hall;

    const bed = this.noise(ctx, 9);
    const layer = (type: BiquadFilterType, freq: number, q: number, rate: number) => {
      const src = ctx.createBufferSource();
      src.buffer = bed;
      src.loop = true;
      src.playbackRate.value = rate;
      const tone = ctx.createBiquadFilter();
      tone.type = type;
      tone.frequency.value = freq;
      tone.Q.value = q;
      const gain = ctx.createGain();
      gain.gain.value = 0;
      src.connect(tone).connect(gain).connect(master);
      src.start();
      return { gain, tone };
    };
    this.sea = layer('lowpass', 620, 0.4, 1);
    this.wind = layer('bandpass', 520, 1.6, 1.7);

    const bus = ctx.createGain();
    bus.gain.value = 0;
    const soft = ctx.createBiquadFilter();
    soft.type = 'lowpass';
    soft.frequency.value = 900;
    bus.connect(soft);
    soft.connect(master);
    soft.connect(hall);
    this.droneBus = bus;
    for (let i = 0; i < VOICES; i++) {
      const osc = ctx.createOscillator();
      osc.type = i % 2 ? 'sine' : 'triangle';
      const gain = ctx.createGain();
      gain.gain.value = 0;
      osc.connect(gain).connect(bus);
      osc.start();
      this.drone.push({ osc, gain });
    }
  }

  /** depth: 0 在罩外 … 1 在岛边；speed: 沿路线的速度；wind: 天气 */
  update(dt: number, o: { depth: number; speed: number; wind: number; sea: number }): void {
    const { ctx, sea, wind, droneBus } = this;
    if (!ctx || !this.on || !sea || !wind || !droneBus) return;
    const t = ctx.currentTime;
    const swell = 0.6 + 0.4 * Math.sin(t * 0.47) * Math.sin(t * 0.19 + 1);
    sea.gain.gain.setTargetAtTime((0.28 + 0.42 * o.sea) * swell, t, 0.4);
    sea.tone.frequency.setTargetAtTime(340 + 620 * o.depth, t, 0.4);
    wind.gain.gain.setTargetAtTime(0.05 + 0.4 * o.wind * (0.5 + 0.5 * Math.sin(t * 0.31)), t, 0.6);
    wind.tone.frequency.setTargetAtTime(380 + 420 * o.wind + 90 * Math.sin(t * 0.23), t, 0.6);
    droneBus.gain.setTargetAtTime(0.05 + 0.03 * Math.min(1.5, Math.abs(o.speed)), t, 0.8);
    this.phase = (((this.phase + (dt * (0.35 + 0.65 * o.speed)) / PERIOD) % 1) + 1) % 1;
    this.drone.forEach(({ osc, gain }, i) => {
      // 每条音都在往下滑，滑到底时已经听不见，再从最高处悄悄接上
      const x = ((((i + 1 - this.phase) / VOICES) % 1) + 1) % 1;
      const f = 24.5 * Math.pow(2, x * VOICES);
      osc.frequency.setTargetAtTime(f, t, 0.05);
      const w = Math.sin(Math.PI * x);
      gain.gain.setTargetAtTime((w * w * w * 0.55) / (1 + f / 420), t, 0.05);
    });
  }

  private strike(freq: number, at: number, loud: number, long: number): void {
    const { ctx, master, hall } = this;
    if (!ctx || !master || !hall) return;
    const partials: [number, number, number][] = [
      [1, 1, 1],
      [2.71, 0.42, 0.6],
      [5.18, 0.2, 0.34],
      [8.2, 0.07, 0.2],
    ];
    for (const [r, a, d] of partials) {
      const osc = ctx.createOscillator();
      osc.frequency.value = freq * r;
      const g = ctx.createGain();
      g.gain.setValueAtTime(0, at);
      g.gain.linearRampToValueAtTime(loud * a, at + 0.006);
      g.gain.exponentialRampToValueAtTime(1e-4, at + long * d);
      osc.connect(g);
      g.connect(master);
      g.connect(hall);
      osc.start(at);
      osc.stop(at + long * d + 0.05);
    }
  }

  /** 指出差别 */
  chime(level: number): void {
    if (!this.ctx || !this.on) return;
    const scale = [0, 2, 5, 7, 9, 12, 14, 17];
    const f = 392 * Math.pow(2, (scale[level % 8] - 5) / 12);
    this.strike(f, this.ctx.currentTime, 0.11, 4.2);
    this.strike(f * 1.5, this.ctx.currentTime + 0.16, 0.05, 3.2);
  }

  /** 点错了：木头闷响一声 */
  knock(): void {
    if (!this.ctx || !this.on) return;
    this.strike(150, this.ctx.currentTime, 0.07, 0.22);
  }

  /** 穿过玻璃 */
  cross(): void {
    if (!this.ctx || !this.on) return;
    this.strike(1180, this.ctx.currentTime, 0.035, 2.6);
    this.strike(884, this.ctx.currentTime + 0.07, 0.03, 3);
  }
}
