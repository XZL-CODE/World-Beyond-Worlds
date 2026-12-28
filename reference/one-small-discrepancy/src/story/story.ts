/**
 * 剧情状态：镜头走到哪儿、每层的差别有没有被指出来、每层世界的时钟。
 * 不碰 DOM，也不碰显卡；main.ts 每帧调用 advance()，再把结果交给引擎和界面。
 */
import type { Line } from '../lang.ts';
import type { Features } from '../render/slot.ts';
import { PLACES } from '../world/island/terrain.ts';
import { GIANT, PASS, SURFACE, whaleAt } from '../world/island/whale.ts';
import { FLOAT, S, inward, outward, type V3 } from '../world/scale.ts';
import { Attention, cast } from './attention.ts';
import { COUNT, LANTERNS, SHRINK, STORY, WHALE, featuresAt, lanternLine } from './levels.ts';
import { glassGap, poseAt, stationAt, type Pose } from './path.ts';

export type Verdict = { kind: 'found'; seconds: number } | { kind: 'shown' } | { kind: 'missed' };

export interface StoryEvents {
  /** 途中的旁白 */
  caption: (text: Line, seconds: number) => void;
  verdict: (level: number, v: Verdict) => void;
  crossed: (level: number) => void;
  lanterns: (at: V3[]) => void;
}

const smooth = (a: number, b: number, x: number) => {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};

/** 目光落在哪里：离镜头多远（米），那个世界里的位置，是陆地还是海面 */
interface Seen {
  dist: number;
  at: V3 | null;
  land: boolean;
}

/** 停靠在一只浮球前 */
interface Dock {
  level: number;
  /** 看了多久（秒） */
  spent: number;
  /** 多久没动过手 */
  idle: number;
  /** 进站时的滚动停下来过没有，见 LULL */
  settled: boolean;
  /** 还没指出来就硬往里滚，攒了多少 */
  push: number;
  /** 决定往里走了 */
  go: boolean;
}

/** 开场时离第一站多远（路线上的秒数）：浮球和岛已经都在画面里 */
const OPENING = -1.2;
/** 站台上这么久没人碰过，就当人走开了，替访客指出来，继续走 */
const PATIENCE = 60;
/** 隔这么久没有滚动，才算停过手。触控板松手后还会滚一阵，那不是想往里走 */
const LULL = 0.22;
/** 指出来之后，滚这么多就算想往里走；没指出来也要进去，得连着滚这么多 */
const PUSH = 0.8;
const SHOVE = 12;
/** 攒够之前，镜头最多往前凑这么一点（路线上的秒数） */
const LEAN = 0.7;
/** 进到球里之后，离站几秒时鲸在镜头旁边浮上来 */
const WHALE_MEET = 30;
const MAX_LANTERN_SPOTS = 64;

export class Story {
  /** 路线上的时刻（秒） */
  s = OPENING;
  pose: Pose = poseAt(OPENING);
  /** 滚轮带来的额外速度 */
  boost = 0;
  paused = false;
  /** 说明页开着：人停在原地，只有海浪和云继续走 */
  halt = false;
  /** 引导还在讲：不替访客指出来，也不自己往里走 */
  hold = false;
  /** 按住比较键 */
  comparing = false;
  readonly verdicts = new Map<number, Verdict>();
  attention = new Attention();
  private readonly growth = new Map<number, number>();
  private readonly growing = new Set<number>();
  private readonly clocks = new Map<number, number>();
  private time = 0;
  private docked: Dock | null = null;
  private leaveAt = 0;
  private slow = 1;
  private wheeled = -1;
  private lanternsFor = -1;
  private lanternWords: Line | null = null;
  /** 鲸有自己的时刻：出场要掐着点，世界的时钟却不能跳。没安排过的就跟着世界走 */
  private readonly whales = new Map<number, number>();
  private readonly on: StoryEvents;

  constructor(on: StoryEvents, start = OPENING) {
    this.on = on;
    this.restart(start);
  }

  /** 回到第一只浮球前，什么都没发生过 */
  restart(start = OPENING): void {
    this.s = start;
    this.pose = poseAt(start);
    this.boost = 0;
    this.slow = 1;
    this.docked = null;
    this.comparing = false;
    this.lanternsFor = -1;
    this.lanternWords = null;
    this.attention = new Attention();
    for (const kept of [this.verdicts, this.growth, this.growing, this.clocks, this.whales]) kept.clear();
  }

  /** 当前停靠或即将离开的层；不在站台上则为 null */
  get station(): number | null {
    return this.docked ? this.docked.level : null;
  }

  /** 在路上时，要去第几站、走了几成；停着时为 null */
  get leg(): { to: number; done: number } | null {
    if (this.docked) return null;
    const to = this.nextStation();
    const from = stationAt(to - 1);
    return { to, done: (this.s - from) / (stationAt(to) - from) };
  }

  /** 在这一站看了多久（秒） */
  get spent(): number {
    return this.docked?.spent ?? 0;
  }

  /** 还没指出来就硬往里滚，攒到了几成 */
  get shove(): number {
    const d = this.docked;
    return d && !d.go && !this.verdicts.has(d.level) ? d.push / SHOVE : 0;
  }

  /** 引导讲完了题目，从这时开始计时 */
  rewatch(): void {
    if (this.docked) this.docked.spent = 0;
  }

  clock(level: number): number {
    return this.clocks.get(level) ?? 40 + (((level % 7) + 7) % 7) * 31;
  }

  private whaleTime(level: number): number {
    return this.whales.get(level) ?? this.clock(level);
  }

  private whalePace(level: number): number {
    const t = this.whaleTime(level);
    // 停在站台上还没看出来时，球里那头浮到最高处，慢慢停住
    if (this.docked?.level === level - 1 && !this.verdicts.has(level - 1))
      return Math.max(0, SURFACE.south + 2 - t) * 0.3;
    // 进到球里之后它要在半路上露面，访客赶路，它也得赶
    if (level === this.pose.level && level % COUNT === WHALE + 1 && t < SURFACE.west)
      return Math.max(1, this.slow + this.boost);
    // 隔着玻璃看出去的那头，慢得像一座山在动
    return level < this.pose.level ? 0.42 : 1;
  }

  /** 比较时，球里此刻显示的是不是外面的样子 */
  get swapped(): boolean {
    return this.comparing && this.docked !== null && Math.floor(this.time * 2.6) % 2 === 0;
  }

  features(level: number): Features {
    const f = { ...featuresAt(level, this.growth.get(level) ?? 0), whaleTime: this.whaleTime(level) };
    // 比较键：球里的世界在「自己」和「外面的样子」之间来回切换，只有差别会闪
    if (this.swapped && level === this.pose.level + 1) {
      return { ...featuresAt(level - 1, this.growth.get(level - 1) ?? 0), pebble: f.pebble, whaleTime: f.whaleTime };
    }
    return f;
  }

  wheel(amount: number): void {
    const flowing = this.time - this.wheeled < LULL;
    this.wheeled = this.time;
    const d = this.docked;
    if (d) {
      d.idle = 0;
      d.settled ||= !flowing;
      if (amount > 0 && !d.settled) return;
      if (amount > 0) {
        d.push += amount;
        d.go ||= d.push > (this.verdicts.has(d.level) ? PUSH : SHOVE);
      }
    }
    this.boost = Math.max(-9, Math.min(9, this.boost + amount));
  }

  /** 有操作就重新计时 */
  touch(): void {
    if (this.docked) this.docked.idle = 0;
  }

  /** 看完了，现在就往里走 */
  enter(): void {
    if (this.docked && this.verdicts.has(this.docked.level)) this.docked.go = true;
  }

  /** 指出第 level 层的差别 */
  spot(level: number, by: 'visitor' | 'story'): void {
    const d = this.docked;
    if (!d || d.level !== level || this.verdicts.has(level)) return;
    const story = STORY[level % COUNT];
    const v: Verdict = by === 'visitor' ? { kind: 'found', seconds: d.spent } : { kind: 'shown' };
    this.verdicts.set(level, v);
    this.growing.add(level);
    d.push = 0;
    // 接下来要看的是外面
    this.comparing = false;
    this.on.verdict(level, v);
    this.leaveAt = this.time + story.grow + (story.stay ?? 5);
    if (level % COUNT === WHALE) this.whales.set(level, PASS - 5);
  }

  /** 第 level 层的差别正在外面长出来 */
  isGrowing(level: number): boolean {
    return this.growing.has(level);
  }

  /** 某一层有了结果之后说的话 */
  line(level: number, which: Verdict['kind']): Line {
    if (level % COUNT === LANTERNS && this.lanternWords) return this.lanternWords;
    const story = STORY[level % COUNT];
    return story[which] ?? story.found;
  }

  /** 到第 level 层为止的一整轮里，访客自己指出了几处 */
  score(level: number): number {
    let found = 0;
    for (let k = level - COUNT; k < level; k++) if (this.verdicts.get(k)?.kind === 'found') found++;
    return found;
  }

  /** 鲸在浮球后面露面时，镜头该往哪边多转多少。halfWidth 是画面半宽对应的角度 */
  glance(halfWidth: number): number {
    const at = this.docked?.level ?? 0;
    if (at % COUNT !== WHALE || !this.verdicts.has(at)) return 0;
    const t = this.whaleTime(at);
    if (t < PASS - 4 || t > PASS + 8) return 0;
    const { at: whale } = whaleAt(t);
    const { cam, yaw } = this.pose;
    const off = Math.atan2(whale[0] - cam[0], cam[2] - whale[2]) + 0.47 * halfWidth - yaw;
    return off - Math.round(off / (2 * Math.PI)) * 2 * Math.PI;
  }

  advance(dt: number): void {
    if (this.halt) {
      this.tick(dt);
      return;
    }
    this.time += dt;
    for (const level of this.growing) {
      const g = Math.min(1, (this.growth.get(level) ?? 0) + dt / STORY[level % COUNT].grow);
      this.growth.set(level, g);
      if (g >= 1) this.growing.delete(level);
    }
    const before = this.pose;
    this.move(dt);
    this.pose = poseAt(this.s);
    if (before.level !== this.pose.level) this.cross(before.level, this.pose.level);
    this.tick(dt);
    for (const [n, t] of this.whales) this.whales.set(n, t + dt * this.whalePace(n));
    this.plant();
    this.greet(dt);
  }

  private move(dt: number): void {
    this.boost *= Math.exp(-dt * 1.7);
    if (Math.abs(this.boost) < 0.02) this.boost = 0;
    const d = this.docked;
    const n = this.nextStation();
    const next = stationAt(n);
    const gap = next - this.s;
    let rate = this.paused ? 0 : 1;
    if (d) {
      rate = this.leaving(d, dt) ? 1 : 0;
    } else if (gap < 2.6 && this.boost <= 0.6) {
      // 进站时放慢，稳稳停住
      rate *= Math.max(0.12, Math.sqrt(Math.max(0, gap) / 2.6));
    }
    this.slow += (rate - this.slow) * Math.min(1, dt * 2.2);
    const from = this.s;
    this.s = Math.max(-10, this.s + dt * (this.slow + this.boost));
    if (d) {
      this.tether(d, rate, dt);
    } else if (from < next && this.s >= next - 0.02) {
      this.s = next;
      this.boost = Math.min(0, this.boost);
      this.slow = 0;
      this.docked = { level: n, spent: 0, idle: 0, settled: false, push: 0, go: false };
    }
  }

  /** 停靠期间的计时，返回要不要往里走 */
  private leaving(d: Dock, dt: number): boolean {
    d.spent += dt;
    d.idle += dt;
    d.push *= Math.exp(-dt * 0.6);
    const free = !this.paused && !this.hold;
    if (free && d.idle > PATIENCE) this.spot(d.level, 'story');
    if (d.go) return true;
    return free && this.verdicts.has(d.level) && this.time > this.leaveAt && Math.abs(this.boost) < 0.25;
  }

  /** 没打算走的时候，滚一下只是凑近或退开一点，松手又回到原位 */
  private tether(d: Dock, rate: number, dt: number): void {
    const here = stationAt(d.level);
    if (!d.go && !this.verdicts.has(d.level) && this.s > here + LEAN) {
      this.s = here + LEAN;
      this.boost = 0;
    }
    if (rate === 0 && Math.abs(this.boost) < 0.3) this.s += (here - this.s) * (1 - Math.exp(-dt * 1.6));
    if (Math.abs(this.s - here) > 0.9) this.docked = null;
  }

  private nextStation(): number {
    let n = this.pose.trip;
    while (stationAt(n) < this.s + 1e-4) n++;
    return n;
  }

  private cross(from: number, to: number): void {
    if (to > from && !this.verdicts.has(from)) {
      const v: Verdict = { kind: 'missed' };
      this.verdicts.set(from, v);
      this.on.verdict(from, v);
    }
    if (to > from) {
      const missed = this.verdicts.get(from)?.kind === 'missed';
      const line = missed ? this.line(from, 'missed') : SHRINK[from];
      if (line) this.on.caption(line, 7);
    }
    if (to > from && from % COUNT === WHALE) {
      // 里面的那头在石拱门外等着；外面若也长出来了，隔着玻璃能看见它山一样的尾巴慢慢举起来
      this.whales.set(to, SURFACE.west - WHALE_MEET + this.s - stationAt(from));
      this.whales.set(from, GIANT + 1.2);
    }
    this.on.crossed(to);
  }

  /**
   * 从浮球刚进入视野、还看不清里面的时候起，球里的鲸就跟着访客的路程走，
   * 不管路上赶了多快、停了多久，到站时它都刚好浮上来。
   */
  private greet(dt: number): void {
    const { level } = this.pose;
    if (level % COUNT !== WHALE || glassGap(this.pose).outside * S > 48) return;
    const gap = stationAt(level) - this.s;
    const due = SURFACE.south - 2.2 - 1.1 * Math.max(0, gap);
    const t = this.whales.get(level + 1);
    if (t === undefined) this.whales.set(level + 1, due);
    else if (!this.docked && gap > 0) this.whales.set(level + 1, t + (due - t) * (1 - Math.exp(-dt * 4)));
  }

  /** 每层各走各的时钟：外面的巨物看起来应当慢得多 */
  private tick(dt: number): void {
    const { level } = this.pose;
    const { inside, outside } = glassGap(this.pose);
    const deep = smooth(0, 30, inside);
    const near = smooth(900, 60, outside);
    this.clocks.set(level, this.clock(level) + dt);
    this.clocks.set(level + 1, this.clock(level + 1) + dt * (0.75 + 0.25 * near));
    this.clocks.set(level - 1, this.clock(level - 1) + dt * (1 - 0.88 * deep));
  }

  /** 第六层的灯笼：看见它之前一刻，把访客看过的地方定下来 */
  private plant(): void {
    const { level } = this.pose;
    const cycle = Math.floor((level + 1) / COUNT);
    const k = level + 1 - cycle * COUNT;
    if (k !== LANTERNS || this.lanternsFor === cycle) return;
    this.lanternsFor = cycle;
    const { at, seen } = this.attention.spots(MAX_LANTERN_SPOTS);
    this.lanternWords = lanternLine(seen, at.length);
    this.on.lanterns(at);
  }

  /**
   * 指针（或屏幕中心）指向哪里。先看有没有落在浮球上，是的话换到球里的世界再求交。
   * 返回对焦距离，并把停留时间记进注意力地图。
   */
  gaze(from: V3, dir: V3, weight: number): Seen {
    const o: V3 = [from[0] - FLOAT[0], from[1] - FLOAT[1], from[2] - FLOAT[2]];
    const b = o[0] * dir[0] + o[1] * dir[1] + o[2] * dir[2];
    const R = 81.6 * S;
    const h = b * b - (o[0] ** 2 + o[1] ** 2 + o[2] ** 2 - R * R);
    if (h > 0 && b < 0 && -b < 9) {
      const p = inward(from);
      const hit = cast({ from: p, dir }, 520);
      const at = hit && Math.hypot(...hit.at) < 80 ? hit.at : null;
      const land = at !== null && !hit?.sea;
      if (land) this.attention.look(at, weight);
      return { dist: land ? (hit?.dist ?? 0) * S : -b, at, land };
    }
    const hit = cast({ from, dir });
    const at = hit?.at ?? null;
    const land = at !== null && !hit?.sea;
    if (land) this.attention.look(at, weight);
    return { dist: hit ? Math.min(hit.dist, 160) : 160, at, land };
  }

  /** 第 level 层的差别此刻在镜头坐标系里的位置：球里一处、背后的大世界一处 */
  targets(level: number): { at: V3; r: number }[] {
    const sp = STORY[level % COUNT];
    const inner = sp.spot(this.whaleTime(level + 1));
    const outer = sp.spot(this.whaleTime(level));
    return [
      { at: outward(inner.at), r: inner.r * S },
      { at: outer.at, r: outer.r },
    ];
  }

  /** 同一座灯塔：球里一处、背后一处。引导用它说明两座岛是同一座 */
  landmarks(): { at: V3; r: number }[] {
    const { x, y, z } = PLACES.lighthouse;
    const at: V3 = [x, y + 9, z];
    return [
      { at: outward(at), r: 10.5 * S },
      { at, r: 10.5 },
    ];
  }

  /** 外层的淡化程度：刚穿过玻璃时为 0，靠近下一个浮球时完全隐去 */
  giant(): number {
    const { inside, outside } = glassGap(this.pose);
    const immersion = smooth(0, 26, inside);
    const leave = smooth(4200, 900, outside);
    return immersion + 80 * leave * leave;
  }
}
