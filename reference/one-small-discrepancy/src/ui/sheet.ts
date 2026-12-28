/** 开始页，也是途中随时能翻回来的玩法说明。 */
import type { Lang, Line, Tongue } from '../lang.ts';
import { WORDS } from './words.ts';

const $ = <T extends Element>(q: string): T => document.querySelector(q) as T;

export class Sheet {
  open = true;
  /** 从第一只浮球开始。guided：带着引导走 */
  onStart: (guided: boolean) => void = () => undefined;
  /** 途中翻回来看完了，接着走 */
  onResume: () => void = () => undefined;
  private readonly root = $<HTMLElement>('#sheet');
  private readonly status = $<HTMLElement>('#status');
  private readonly bar = $<HTMLElement>('#bar');
  private readonly go = $<HTMLButtonElement>('#start');
  private readonly over = $<HTMLButtonElement>('#over');
  private readonly langs = [...document.querySelectorAll<HTMLButtonElement>('#langs button')];
  private readonly tongue: Tongue;
  private begun = false;
  private again = false;

  constructor(tongue: Tongue) {
    this.tongue = tongue;
    tongue.put(this.go, WORDS.start);
    tongue.put(this.over, WORDS.guided);
    this.go.addEventListener('click', () => {
      const first = !this.begun;
      this.hide();
      if (first) this.onStart(!this.again);
      else this.onResume();
    });
    this.over.addEventListener('click', () => {
      this.hide();
      this.onStart(true);
    });
    for (const b of this.langs) {
      b.addEventListener('click', () => {
        tongue.use(b.dataset.lang as Lang);
        this.mark();
      });
    }
    window.addEventListener('keydown', (e) => {
      if (!this.open || !this.begun || e.repeat || e.defaultPrevented) return;
      if (e.code === 'Escape' || e.code === 'KeyH') this.go.click();
    });
    this.mark();
  }

  /** 载入到哪一步了，k 是总进度 */
  loading(line: Line, k: number): void {
    this.tongue.put(this.status, line);
    this.bar.style.transform = `scaleX(${k})`;
  }

  fail(line: Line): void {
    this.tongue.put(this.status, line);
    this.root.classList.add('failed');
  }

  /** 载好了。来过的人可以直接开始，也可以再看一遍引导 */
  ready(again: boolean): void {
    this.again = again;
    this.over.hidden = !again;
    this.root.classList.add('ready');
    if (document.activeElement === document.body) this.go.focus({ preventScroll: true });
  }

  show(): void {
    this.open = true;
    this.over.hidden = false;
    this.tongue.put(this.go, WORDS.resume);
    this.tongue.put(this.over, WORDS.over);
    this.root.classList.remove('away');
    this.root.inert = false;
    this.mark();
    this.go.focus({ preventScroll: true });
  }

  private mark(): void {
    for (const b of this.langs) b.setAttribute('aria-pressed', String(b.dataset.lang === this.tongue.lang));
  }

  private hide(): void {
    this.open = false;
    this.begun = true;
    // 焦点不能留在收起来的按钮上，不然空格还在按它
    if (this.root.contains(document.activeElement)) (document.activeElement as HTMLElement).blur();
    this.root.classList.add('away');
    this.root.inert = true;
  }

  /** 盖住了左边多宽，或者横贯画面时下边多高（占画面的比例） */
  cover(): { left: number; foot: number } {
    const { offsetWidth: w, offsetHeight: h } = this.root;
    const across = w >= window.innerWidth - 1;
    return across ? { left: 0, foot: h / window.innerHeight } : { left: w / window.innerWidth, foot: 0 };
  }
}
