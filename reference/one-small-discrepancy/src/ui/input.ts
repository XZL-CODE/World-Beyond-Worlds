/** 鼠标、触摸、触控板与键盘，统一成几个动作。 */
interface InputEvents {
  /** 沿路线前进（正）或后退 */
  travel: (amount: number) => void;
  /** 转头，单位为画面高度的比例 */
  look: (dx: number, dy: number) => void;
  pick: (x: number, y: number) => void;
  compare: (on: boolean) => void;
  pause: () => void;
  sound: () => void;
  guide: () => void;
  any: () => void;
}

export class Input {
  /** 说明页开着时，画面不接受操作 */
  enabled = false;
  /** 指针位置，-1..1，y 向上 */
  x = 0;
  y = 0;
  /** 指针是否真的动过；没动过就用画面中心 */
  active = false;
  /** 指针动过多少次，用来判断停下以后动过没有 */
  moves = 0;
  dragging = false;
  private readonly on: InputEvents;
  private readonly el: HTMLElement;
  private readonly pointers = new Map<number, { x: number; y: number }>();
  private moved = 0;
  private down = 0;

  constructor(el: HTMLElement, on: InputEvents) {
    this.el = el;
    this.on = on;
    el.addEventListener('pointerdown', (e) => this.press(e));
    el.addEventListener('pointermove', (e) => this.move(e));
    el.addEventListener('pointerup', (e) => this.release(e));
    el.addEventListener('pointercancel', (e) => this.release(e));
    el.addEventListener('contextmenu', (e) => e.preventDefault());
    window.addEventListener(
      'wheel',
      (e) => {
        if (!this.enabled) return;
        e.preventDefault();
        on.any();
        const unit = e.deltaMode === 1 ? 18 : e.deltaMode === 2 ? 400 : 1;
        // 触控板捏合会带 ctrlKey：张开 = 往里走
        on.travel(e.ctrlKey ? -e.deltaY * 0.09 : e.deltaY * unit * 0.011);
      },
      { passive: false },
    );
    window.addEventListener('keydown', (e) => this.key(e, true));
    window.addEventListener('keyup', (e) => this.key(e, false));
    window.addEventListener('blur', () => on.compare(false));
  }

  private key(e: KeyboardEvent, down: boolean): void {
    if (!this.enabled || e.metaKey || e.ctrlKey || e.altKey) return;
    const onButton = e.target instanceof HTMLButtonElement;
    if (e.code === 'Space') {
      if (onButton) return;
      e.preventDefault();
      if (!e.repeat) this.on.compare(down);
      return;
    }
    if (!down) return;
    const { on } = this;
    on.any();
    if (e.code === 'ArrowUp' || e.code === 'KeyW' || e.code === 'PageDown') on.travel(e.repeat ? 0.5 : 1.4);
    else if (e.code === 'ArrowDown' || e.code === 'KeyS' || e.code === 'PageUp') on.travel(e.repeat ? -0.5 : -1.4);
    else if (e.code === 'ArrowLeft') on.look(0.08, 0);
    else if (e.code === 'ArrowRight') on.look(-0.08, 0);
    else if (e.code === 'KeyP' && !e.repeat) on.pause();
    else if (e.code === 'KeyM' && !e.repeat) on.sound();
    else if (e.code === 'KeyH' && !e.repeat) on.guide();
    else return;
    e.preventDefault();
  }

  private place(e: PointerEvent): void {
    this.x = (e.clientX / window.innerWidth) * 2 - 1;
    this.y = 1 - (e.clientY / window.innerHeight) * 2;
    this.active = true;
    this.moves++;
  }

  private press(e: PointerEvent): void {
    if (!this.enabled) return;
    this.el.setPointerCapture(e.pointerId);
    this.pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    this.moved = this.pointers.size > 1 ? 99 : 0;
    this.down = performance.now();
    this.place(e);
    this.on.any();
  }

  private move(e: PointerEvent): void {
    const p = this.pointers.get(e.pointerId);
    if (!p) {
      if (e.pointerType !== 'mouse') return;
      this.place(e);
      this.on.any();
      return;
    }
    const dx = e.clientX - p.x;
    const dy = e.clientY - p.y;
    if (this.pointers.size === 2) {
      const [a, b] = [...this.pointers.values()];
      const before = Math.hypot(a.x - b.x, a.y - b.y);
      p.x = e.clientX;
      p.y = e.clientY;
      this.on.travel((Math.hypot(a.x - b.x, a.y - b.y) - before) * 0.03);
      return;
    }
    p.x = e.clientX;
    p.y = e.clientY;
    this.moved += Math.hypot(dx, dy);
    if (this.moved < 5) return;
    this.dragging = true;
    this.el.classList.add('dragging');
    this.on.any();
    const h = window.innerHeight;
    if (e.pointerType === 'touch') {
      // 单指：竖划前进，横划转头
      this.on.travel((-dy / h) * 7);
      this.on.look(dx / h, 0);
    } else {
      this.on.look(dx / h, dy / h);
      this.place(e);
    }
  }

  private release(e: PointerEvent): void {
    if (!this.pointers.delete(e.pointerId)) return;
    const quick = performance.now() - this.down < 600;
    if (this.pointers.size === 0) {
      if (this.moved < 5 && quick && e.type === 'pointerup') this.on.pick(e.clientX, e.clientY);
      this.dragging = false;
      this.el.classList.remove('dragging');
    }
  }
}
