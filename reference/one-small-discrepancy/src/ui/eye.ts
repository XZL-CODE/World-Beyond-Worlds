/**
 * 镜头。路线给出位置和朝向，这里再叠加：访客转头与视差、比较时凑近、对焦，以及给界面让出位置。
 * 岛上跟着目光走的两样东西（访客的光、天文台的圆顶）也由它决定朝哪儿。
 */
import type { View } from '../render/engine.ts';
import { glassGap } from '../story/path.ts';
import type { Story } from '../story/story.ts';
import { DOME_AT } from '../world/island/observatory.ts';
import { cross } from '../world/kit.ts';
import { LOG_SCALE, S, outward, type V3 } from '../world/scale.ts';
import type { Input } from './input.ts';

export interface ScreenSpot {
  x: number;
  y: number;
  r: number;
}

/** 比较时凑近看哪里，视角收到几成 */
const SMALL: V3 = outward([0, 9, 4]);
const CLOSER = 0.6;

export const smooth = (a: number, b: number, x: number) => {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
export const clamp = (v: number, a: number, b: number) => Math.min(b, Math.max(a, v));
const ease = (dt: number, rate: number) => 1 - Math.exp(-dt * rate);
const sub = (a: V3, b: V3): V3 => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const dot = (a: V3, b: V3) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
/** 把 to 换成离 from 最近的同一个角度 */
const nearest = (to: number, from: number) => to + Math.round((from - to) / (2 * Math.PI)) * 2 * Math.PI;

export class Eye {
  view: View = { cam: [0, 0, 0], right: [1, 0, 0], up: [0, 1, 0], fwd: [0, 0, -1], fov: 1, shift: [0, 0] };
  /** 界面盖住了一边，画面该平移到哪儿，见 View.shift */
  room: [number, number] = [0, 0];
  /** 替访客对焦的地方；null 表示跟着他自己的目光 */
  lead: V3 | null = null;
  aim = { yaw: 0, pitch: 0.5 };
  you: { at: V3; amount: number } = { at: [0, 6, 0], amount: 0 };
  /** 到浮球玻璃的距离（米） */
  toFloat = 1;
  /** 对焦距离的对数 */
  private focus = 0;
  private readonly turn = { yaw: 0, pitch: 0 };
  private readonly sway = { x: 0, y: 0 };
  private shift: [number, number] | null = null;
  private time = 0;
  private glance = 0;
  private close = 0;
  private level = 0;
  private stop: { at: number | null; moves: number } = { at: null, moves: 0 };
  private readonly story: Story;
  private readonly input: Input;
  private readonly still: boolean;

  constructor(story: Story, input: Input, still: boolean) {
    this.story = story;
    this.input = input;
    this.still = still;
    this.reset();
  }

  /** 剧情重新开始时，对焦和转头也回到原位 */
  reset(): void {
    this.level = this.story.pose.level;
    this.focus = 0;
    this.turn.yaw = this.turn.pitch = 0;
  }

  /** 访客拖动，单位是画面高度的比例 */
  look(dx: number, dy: number): void {
    const k = this.view.fov * 1.15;
    this.turn.yaw = clamp(this.turn.yaw - dx * k, -2.6, 2.6);
    this.turn.pitch = clamp(this.turn.pitch + dy * k, -1.1, 1.1);
  }

  get focusAt(): number {
    return Math.exp(this.focus);
  }

  /** 光圈按瞳孔大小算：对焦越远，能虚的只剩贴着镜头的东西 */
  get aperture(): number {
    return (0.0028 + 0.02 * smooth(1.2, 9, this.toFloat)) / this.focusAt;
  }

  /** 停在浮球前时，球里那圈海落在画面的哪里（像素）：半宽，和下缘到画面顶的距离 */
  get sea(): { reach: number; foot: number } {
    const half = window.innerHeight / 2;
    const k = Math.tan((57 * Math.PI) / 360) / Math.tan(this.wide(57) / 2);
    return { reach: half * 0.6 * k, foot: half * (1 + 0.5 * k) };
  }

  /** 竖屏时把视角放宽，保证岛的左右都在画面里。角度进，弧度出 */
  private wide(degrees: number): number {
    const k = Math.pow(Math.max(1, (1.15 * window.innerHeight) / window.innerWidth), 0.7);
    return Math.min(1.5, 2 * Math.atan(Math.tan((degrees * Math.PI) / 360) * k));
  }

  move(dt: number): void {
    this.time += dt;
    const { story, input, still, turn, sway } = this;
    const { pose } = story;
    if (pose.level !== this.level) {
      this.focus += (pose.level - this.level) * LOG_SCALE;
      this.level = pose.level;
    }
    const toFloat = Math.max(0.05, (glassGap(pose).outside + 81.6) * S);
    this.toFloat = toFloat;

    // 拖动松手后慢慢回正；停在站台上时多留一会儿
    if (!input.dragging) {
      const back = Math.exp(-dt * (story.station !== null ? 0.35 : 0.7));
      turn.yaw *= back;
      turn.pitch *= back;
    }
    const idle = still || input.dragging;
    sway.x += ((idle ? 0 : input.x) - sway.x) * ease(dt, 2.4);
    sway.y += ((idle ? 0 : input.y) - sway.y) * ease(dt, 2.4);
    const reach = clamp(toFloat * 0.075, 0, 0.55);
    const breath = still ? 0 : 0.03;
    const ox = sway.x * reach + Math.sin(this.time * 0.53) * reach * breath * 2;
    const oy = sway.y * reach * 0.45 + Math.sin(this.time * 0.41 + 1) * reach * breath;

    let fov = this.wide(pose.fov);
    const aspect = window.innerWidth / window.innerHeight;
    const aside = still ? 0 : story.glance(Math.atan(Math.tan(fov / 2) * aspect));
    this.glance += (aside - this.glance) * ease(dt, 0.9);

    let yaw = pose.yaw + turn.yaw + this.glance - Math.atan2(ox, toFloat) * smooth(3, 1, toFloat) + sway.x * 0.03;
    let pitch = pose.pitch + turn.pitch - Math.atan2(oy, toFloat) * smooth(3, 1, toFloat) + sway.y * 0.02;
    const side = [Math.cos(yaw), Math.sin(yaw)];
    const cam: V3 = [pose.cam[0] + side[0] * ox, Math.max(0.03, pose.cam[1] + oy), pose.cam[2] + side[1] * ox];

    // 比较的时候凑近小岛
    const comparing = story.comparing && story.station !== null;
    this.close += ((comparing && !still ? 1 : 0) - this.close) * ease(dt, 5);
    const d = sub(SMALL, cam);
    yaw += (nearest(Math.atan2(d[0], -d[2]), yaw) - yaw) * this.close;
    pitch += (Math.atan2(d[1], Math.hypot(d[0], d[2])) - pitch) * this.close;
    fov *= 1 - (1 - CLOSER) * this.close;
    pitch = clamp(pitch, -1.45, 1.45);

    const fwd: V3 = [Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch)];
    const right: V3 = [Math.cos(yaw), 0, Math.sin(yaw)];
    const from = this.shift ?? this.room;
    const k = still ? 1 : ease(dt, 3.2);
    this.shift = [from[0] + (this.room[0] - from[0]) * k, from[1] + (this.room[1] - from[1]) * k];
    this.view = { cam, right, up: cross(right, fwd), fwd, fov, shift: this.shift };
    this.gaze(dt, comparing);
  }

  /** 目光落在哪里：对焦、圆顶、访客的光都跟着它 */
  private gaze(dt: number, comparing: boolean): void {
    const { story, input, view, lead, you, aim } = this;
    if (story.station !== this.stop.at) this.stop = { at: story.station, moves: input.moves };
    let dist: number;
    let at: V3 | null = null;
    let land = false;
    if (lead && !comparing) {
      dist = Math.hypot(...sub(lead, view.cam));
    } else {
      // 刚停下、指针还没动过的时候，和比较的时候，焦点都落在球里的小岛上
      const inward = comparing || (this.stop.at !== null && this.stop.moves === input.moves);
      const d = sub(SMALL, view.cam);
      const l = Math.hypot(...d);
      const small: V3 = [d[0] / l, d[1] / l, d[2] / l];
      const dir = inward ? small : input.active ? this.rayAt(input.x, input.y) : view.fwd;
      const seen = story.gaze(view.cam, dir, inward || story.halt ? 0 : dt * (input.active ? 1 : 0.35));
      ({ dist, at, land } = seen);
    }
    this.focus += (Math.log(dist) - this.focus) * ease(dt, 2.6);
    you.amount += ((at ? 1 : 0.35) - you.amount) * ease(dt, 2);
    if (!at) return;
    const to: V3 = [at[0], at[1] + 1.5, at[2]];
    you.at = you.at.map((v, i) => v + (to[i] - v) * ease(dt, 4)) as V3;
    if (!land) return;
    const d = sub(at, DOME_AT);
    const tilt = clamp(Math.atan2(d[1], Math.hypot(d[0], d[2])), 0.12, 1.2);
    this.aim = {
      yaw: aim.yaw + (nearest(Math.atan2(-d[0], -d[2]), aim.yaw) - aim.yaw) * ease(dt, 1.3),
      pitch: aim.pitch + (tilt - aim.pitch) * ease(dt, 1.3),
    };
  }

  /** 屏幕上一点（-1..1，y 向上）对应的视线 */
  rayAt(x: number, y: number): V3 {
    const { fwd, right, up, fov, shift } = this.view;
    const ty = Math.tan(fov / 2);
    const tx = (ty * window.innerWidth) / window.innerHeight;
    const d = [0, 1, 2].map((i) => fwd[i] + right[i] * (x - shift[0]) * tx + up[i] * (y - shift[1]) * ty);
    const l = Math.hypot(...d);
    return [d[0] / l, d[1] / l, d[2] / l];
  }

  /** 当前层里的一点落在屏幕哪里（像素） */
  project(p: V3, r: number): ScreenSpot | null {
    const { cam, fwd, right, up, fov, shift } = this.view;
    const d = sub(p, cam);
    const z = dot(fwd, d);
    if (z <= 0) return null;
    const [w, h] = [window.innerWidth / 2, window.innerHeight / 2];
    const k = h / Math.tan(fov / 2) / z;
    return { x: w * (1 + shift[0]) + dot(right, d) * k, y: h * (1 - shift[1]) - dot(up, d) * k, r: r * k };
  }
}
