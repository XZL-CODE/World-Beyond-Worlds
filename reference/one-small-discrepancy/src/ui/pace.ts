/**
 * 画质调节。目标是稳定 60 帧：慢了就降分辨率，宽裕一阵再试着升回去。
 * 分辨率降到底还是慢，就再减一批草叶。120Hz 屏幕上隔帧渲染，省下来的时间用在分辨率上。
 */
const TARGET = 1000 / 60;
/** 每次判断看多少帧；很慢的机器凑够这么长时间也判断一次 */
const BATCH = 45;
const BATCH_MS = 1500;

export class Pace {
  dpr: number;
  /** 分辨率已经降到底，还要再省 */
  lean = false;
  private readonly max: number;
  private readonly min = 0.75;
  private readonly frames: number[] = [];
  private spent = 0;
  private last = 0;
  private calm = 0;
  private ceiling: number;
  private ceilingUntil = 0;
  private refresh = 0;
  private skip = false;
  private hold = 0;

  constructor(max: number, start: number) {
    this.max = max;
    this.dpr = Math.min(start, max);
    this.ceiling = max;
  }

  /** 这一次回调要不要渲染 */
  tick(now: number): boolean {
    const d = now - this.last;
    this.last = now;
    if (d > 0 && d < 100) this.refresh = this.refresh ? this.refresh * 0.95 + d * 0.05 : d;
    if (this.refresh < 10.5 && this.refresh > 0) {
      this.skip = !this.skip;
      return !this.skip;
    }
    return true;
  }

  /** 交出一帧的实际间隔，返回新的像素比；不需要改时返回 null */
  report(ms: number, now: number): number | null {
    // 隔了几秒才来的一帧是切走了标签页，不是慢
    if (now < this.hold || ms > 3000) return null;
    this.frames.push(ms);
    this.spent += ms;
    if (this.frames.length < BATCH && (this.spent < BATCH_MS || this.frames.length < 4)) return null;
    const sorted = [...this.frames].sort((a, b) => a - b);
    const typical = sorted[Math.floor(sorted.length * 0.6)];
    this.frames.length = 0;
    this.spent = 0;
    if (now > this.ceilingUntil) this.ceiling = this.max;
    if (typical > TARGET * 1.16) {
      this.calm = 0;
      if (this.dpr <= this.min) {
        this.lean = true;
        return null;
      }
      this.ceiling = this.dpr * 0.98;
      this.ceilingUntil = now + 45000;
      const k = Math.max(0.6, Math.min(0.92, Math.sqrt(TARGET / typical)));
      return this.set(this.dpr * k, now);
    }
    this.calm++;
    if (this.calm >= 6 && this.dpr < this.ceiling - 0.05) {
      this.calm = 0;
      return this.set(Math.min(this.ceiling, this.dpr * 1.12), now);
    }
    return null;
  }

  private set(v: number, now: number): number | null {
    const next = Math.min(this.max, Math.max(this.min, Math.round(v * 20) / 20));
    if (next === this.dpr) return null;
    this.dpr = next;
    this.hold = now + 700;
    return next;
  }
}
