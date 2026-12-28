/**
 * 「现在该做什么」：第一只浮球前的新手引导，之后每一站的任务，走完一轮的结果。
 * 只决定标签上该出现哪一张，不碰 DOM；文字在 ui/words.ts，样子在 ui/label.ts。
 */
import type { V3 } from '../world/scale.ts';
import { COUNT } from './levels.ts';
import type { Story, Verdict } from './story.ts';

/** 引导的几课。每一课都要访客自己做到，才讲下一课 */
export const LESSONS = ['twins', 'blink', 'point', 'enter', 'inside'] as const;
export type Lesson = (typeof LESSONS)[number];

export type Card =
  | { kind: 'twins' | 'blink' | 'point' | 'inside' }
  | { kind: 'enter'; by: Verdict['kind'] }
  | { kind: 'ask'; level: number }
  | { kind: 'answer'; level: number; verdict: Verdict }
  | { kind: 'sum'; found: number };

/** 按住比较这么久，就算看见它在闪了 */
const SEEN = 1.1;
/** 最后一课自己收起来的时间 */
const LINGER = 22;
/** 两座灯塔轮流对焦，每座停这么久 */
const RACK = 2.6;
/** 看了这么久还没用过比较，提醒一下 */
const STUCK = 14;

export class Guide {
  lesson: Lesson | null = null;
  /** 途中自己滚过了，不必再提醒可以走快些 */
  hurried = false;
  private time = 0;
  private compared = 0;
  private misses = 0;
  private at: number | null = null;
  /** 已经看过结果的那一轮 */
  private summed = 0;
  private readonly story: Story;
  private readonly done: () => void;

  constructor(story: Story, done: () => void) {
    this.story = story;
    this.done = done;
  }

  /** 从第一课讲起 */
  begin(): void {
    this.turn('twins');
    this.story.hold = true;
    this.summed = 0;
  }

  skip(): void {
    if (this.lesson) this.finish();
  }

  /** 标签上的「下一步」 */
  next(): void {
    if (this.lesson === 'twins') {
      this.turn('blink');
      this.story.rewatch();
    } else if (this.lesson === 'inside') {
      this.finish();
    } else {
      this.summed = this.story.station ?? this.summed;
    }
  }

  /** 点了一处，两边是一样的 */
  miss(): void {
    this.misses++;
  }

  advance(dt: number): void {
    const { story } = this;
    this.time += dt;
    if (story.station !== this.at) {
      this.at = story.station;
      this.compared = 0;
      this.misses = 0;
    }
    if (this.at !== null && story.comparing) this.compared += dt;
    if (!this.lesson) return;
    if (this.lesson === 'inside') {
      if (this.time > LINGER) this.finish();
    } else if (story.pose.level > 0) {
      this.turn('inside');
      story.hold = false;
    } else if (story.verdicts.has(0)) {
      if (this.lesson !== 'enter') this.turn('enter');
    } else if (this.lesson === 'blink' && this.compared > SEEN) {
      this.turn('point');
    }
  }

  /** 此刻标签上该是哪一张；null 表示没有要做的事 */
  get card(): Card | null {
    const { story, lesson } = this;
    // 头尾两课不必等停稳了才讲
    if (lesson === 'twins' || lesson === 'inside') return { kind: lesson };
    const level = story.station;
    if (level === null) return null;
    const verdict = story.verdicts.get(level);
    if (lesson)
      return verdict || lesson === 'enter' ? { kind: 'enter', by: verdict?.kind ?? 'found' } : { kind: lesson };
    if (verdict) return { kind: 'answer', level, verdict };
    if (level > this.summed && level % COUNT === 0) return { kind: 'sum', found: story.score(level) };
    return { kind: 'ask', level };
  }

  /** 该提醒用「比较」了 */
  get nudge(): boolean {
    if (this.at === null || this.story.verdicts.has(this.at)) return false;
    return this.lesson === 'blink' || this.misses > 1 || (this.compared < SEEN && this.story.spent > STUCK);
  }

  /** 引导里一直点不中，就把范围圈出来 */
  get narrow(): boolean {
    return this.lesson === 'point' && (this.misses > 1 || this.time > STUCK);
  }

  /** 替访客把焦点放在哪儿：讲两座岛时轮流看，长出来时看外面那座。null 表示跟着他自己的目光 */
  get lead(): V3 | null {
    const { story, at } = this;
    if (this.lesson === 'twins') return story.landmarks()[Math.floor(this.time / RACK) % 2].at;
    return at !== null && story.isGrowing(at) ? story.targets(at)[1].at : null;
  }

  private turn(lesson: Lesson): void {
    this.lesson = lesson;
    this.time = 0;
    this.misses = 0;
  }

  private finish(): void {
    this.lesson = null;
    this.story.hold = false;
    this.done();
  }
}
