/** 画面角上的那张标签：现在该做什么，以及做这件事的按钮。 */
import type { Line, Tongue } from '../lang.ts';
import type { Copy } from './words.ts';
import { WORDS } from './words.ts';

const $ = <T extends Element>(q: string): T => document.querySelector(q) as T;

/** 鼠标点过的按钮不留焦点，不然接下来按空格会再点它一次，而不是比较 */
export function press(b: HTMLButtonElement, fn: () => void): void {
  b.addEventListener('click', (e) => {
    if (e.detail > 0) b.blur();
    fn();
  });
}

interface LabelEvents {
  next: () => void;
  skip: () => void;
  tell: () => void;
  enter: () => void;
  compare: (on: boolean) => void;
}

interface Extra {
  /** 在引导里，可以跳过 */
  lesson: boolean;
  /** 提醒用「比较」 */
  nudge: boolean;
  /** 补在最下面的一句 */
  note: Line | null;
}

export class Label {
  readonly root = $<HTMLElement>('#label');
  private readonly count = $<HTMLElement>('#label .count');
  private readonly title = $<HTMLElement>('#label h2');
  private readonly say = $<HTMLElement>('#label .say');
  private readonly note = $<HTMLElement>('#label .note');
  private readonly buttons = {
    next: $<HTMLButtonElement>('#next'),
    enter: $<HTMLButtonElement>('#enter'),
    compare: $<HTMLButtonElement>('#compare'),
    tell: $<HTMLButtonElement>('#tell'),
    skip: $<HTMLButtonElement>('#skip'),
  };
  private readonly tongue: Tongue;
  private key = '';

  constructor(tongue: Tongue, on: LabelEvents) {
    this.tongue = tongue;
    const { next, enter, compare, tell, skip } = this.buttons;
    tongue.put(enter, WORDS.enter);
    tongue.put($('#compare span'), WORDS.compare);
    tongue.put($('#compare kbd'), WORDS.space);
    tongue.put(tell, WORDS.tell);
    tongue.put(skip, WORDS.skip);
    press(next, on.next);
    press(enter, on.enter);
    press(tell, on.tell);
    press(skip, on.skip);
    compare.addEventListener('pointerdown', (e) => {
      compare.setPointerCapture(e.pointerId);
      on.compare(true);
    });
    for (const ev of ['pointerup', 'pointercancel', 'blur'] as const)
      compare.addEventListener(ev, () => on.compare(false));
    compare.addEventListener('contextmenu', (e) => e.preventDefault());
    compare.addEventListener('keydown', (e) => {
      if ((e.code === 'Space' || e.code === 'Enter') && !e.repeat) on.compare(true);
    });
    compare.addEventListener('keyup', () => on.compare(false));
  }

  /** 占着画面左下方的哪一块（像素），没露面时为 null */
  box(): { top: number; right: number; width: number } | null {
    if (!this.root.classList.contains('on')) return null;
    const { offsetLeft, offsetTop, offsetWidth } = this.root;
    return { top: offsetTop, right: offsetLeft + offsetWidth, width: offsetWidth };
  }

  /** key 变了才换内容。按钮一直是那几个，只是藏起来或露出来，按着不放时换内容也不会断 */
  show(key: string, copy: Copy | null, extra: Extra): void {
    const { next, enter, compare, tell, skip } = this.buttons;
    compare.classList.toggle('nudge', extra.nudge);
    if (extra.note) this.tongue.put(this.note, extra.note);
    this.note.hidden = !extra.note;
    if (key === this.key) return;
    this.key = key;
    this.root.classList.toggle('on', copy !== null);
    this.root.inert = copy === null;
    if (!copy) return;
    const held = this.root.contains(document.activeElement);
    this.tongue.put(this.count, copy.count);
    this.tongue.put(this.title, copy.title);
    this.tongue.put(this.say, copy.say);
    if (copy.next) this.tongue.put(next, copy.next);
    next.hidden = !copy.next;
    enter.hidden = !copy.enter;
    compare.hidden = !copy.compare;
    tell.hidden = !copy.tell;
    skip.hidden = !extra.lesson;
    // 键盘用户按完「下一步」，焦点落到新的主按钮上，不会掉回页面开头
    if (held) [next, enter, compare].find((b) => !b.hidden)?.focus({ preventScroll: true });
  }
}
