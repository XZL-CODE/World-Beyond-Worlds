/** 画面上的旁白、账目，以及贴着三维物体走的圈、线和名牌。 */
import type { Line, Tongue } from '../lang.ts';
import type { ScreenSpot } from './eye.ts';
import { WORDS } from './words.ts';

const $ = <T extends Element>(q: string): T => document.querySelector(q) as T;

/** 圈最小画多大（像素） */
const LEAST = 11;

export class Hud {
  private readonly captionEl = $<HTMLElement>('#caption');
  private readonly wayEl = $<HTMLElement>('#way');
  private readonly wayText = $<HTMLElement>('#way p');
  private readonly wayDone = $<HTMLElement>('#way b');
  private readonly ledger = $<HTMLElement>('#ledger');
  private readonly marks = $<SVGElement>('#marks');
  private readonly rings = [...document.querySelectorAll<SVGCircleElement>('#marks .ring')];
  private readonly thread = $<SVGLineElement>('#marks .thread');
  private readonly tags = [...document.querySelectorAll<HTMLElement>('.tag')];
  private readonly swapEl = $<HTMLElement>('#swap');
  private readonly tongue: Tongue;
  private captionTimer = 0;
  private marked = 0;
  private going = '';

  constructor(tongue: Tongue) {
    this.tongue = tongue;
    tongue.put(this.ledger, WORDS.ledger, 'aria-label');
    [WORDS.small, WORDS.big].forEach((w, i) => tongue.put(this.tags[i], w));
    [WORDS.small, WORDS.big].forEach((w, i) => tongue.put(this.swapEl.children[i], w));
  }

  caption(line: Line, seconds: number): void {
    window.clearTimeout(this.captionTimer);
    const show = () => {
      this.tongue.put(this.captionEl, line);
      this.captionEl.classList.add('on');
      this.captionTimer = window.setTimeout(() => this.hush(), seconds * 1000);
    };
    if (this.captionEl.classList.contains('on')) {
      this.hush();
      this.captionTimer = window.setTimeout(show, 520);
    } else {
      show();
    }
  }

  /** 收起旁白 */
  hush(): void {
    window.clearTimeout(this.captionTimer);
    this.captionEl.classList.remove('on');
  }

  /** 在路上时的一行字和走了几成；停着时为 null */
  way(line: Line | null, done: number): void {
    this.wayEl.classList.toggle('on', line !== null);
    if (!line) return;
    this.wayDone.style.transform = `scaleX(${done})`;
    if (line.en === this.going) return;
    this.going = line.en;
    this.tongue.put(this.wayText, line);
  }

  /** 账上添一行 */
  enter(line: Line, found: boolean): void {
    const li = document.createElement('li');
    this.tongue.put(li, line);
    if (!found) li.className = 'missed';
    this.ledger.append(li);
  }

  clear(): void {
    this.ledger.replaceChildren();
  }

  /** 在点过的地方留个圈，说一句这里怎么样 */
  tap(x: number, y: number, line: Line): void {
    const el = document.createElement('p');
    el.className = x > window.innerWidth * 0.62 ? 'tap left' : 'tap';
    el.style.left = `${x}px`;
    el.style.top = `${y}px`;
    const text = document.createElement('span');
    this.tongue.put(text, line);
    el.append(text);
    document.body.append(el);
    window.setTimeout(() => el.remove(), 1900);
  }

  /** 两个尺度上的同一处，各画一个圈，中间牵一条线 */
  mark(seconds: number): void {
    this.marked = seconds;
  }

  /** 比较时，标出球里此刻显示的是谁的样子 */
  swap(at: ScreenSpot | null, asBig: boolean): void {
    this.swapEl.classList.toggle('on', at !== null);
    if (!at) return;
    this.swapEl.style.transform = `translate(${at.x}px, ${at.y}px) translate(-50%, -100%)`;
    this.swapEl.children[0].classList.toggle('now', !asBig);
    this.swapEl.children[1].classList.toggle('now', asBig);
  }

  /** alike：圈的是两边相同的东西（纸白，带名牌），否则是差别（朱红） */
  update(dt: number, spots: (ScreenSpot | null)[], alike: boolean): void {
    this.marked = Math.max(0, this.marked - dt);
    const a = Math.min(1, this.marked / 0.8);
    this.marks.classList.toggle('alike', alike);
    this.rings.forEach((c, i) => {
      const s = spots[i];
      const shown = s !== null && s !== undefined && a > 0;
      c.style.opacity = String(shown ? a : 0);
      this.tags[i].classList.toggle('on', shown && alike && spots.length === 2);
      if (!shown) return;
      const r = Math.max(LEAST, s.r);
      c.setAttribute('cx', String(s.x));
      c.setAttribute('cy', String(s.y));
      c.setAttribute('r', String(r));
      this.tags[i].style.transform = `translate(${s.x - r - 9}px, ${s.y}px) translate(-100%, -50%)`;
    });
    this.tie(spots[0] ?? null, spots[1] ?? null, a * 0.8);
  }

  private tie(p: ScreenSpot | null, q: ScreenSpot | null, a: number): void {
    const line = this.thread;
    line.style.opacity = '0';
    if (!p || !q || a <= 0) return;
    const d = Math.hypot(q.x - p.x, q.y - p.y) || 1;
    const [ux, uy] = [(q.x - p.x) / d, (q.y - p.y) / d];
    const [r0, r1] = [Math.max(LEAST, p.r), Math.max(LEAST, q.r)];
    if (d < r0 + r1) return;
    line.style.opacity = String(a);
    line.setAttribute('x1', String(p.x + ux * r0));
    line.setAttribute('y1', String(p.y + uy * r0));
    line.setAttribute('x2', String(q.x - ux * r1));
    line.setAttribute('y2', String(q.y - uy * r1));
  }
}
