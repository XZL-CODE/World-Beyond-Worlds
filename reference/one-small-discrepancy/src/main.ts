import { Tongue } from './lang.ts';
import { Engine, type Frame } from './render/engine.ts';
import { Sound } from './story/audio.ts';
import { Guide } from './story/guide.ts';
import { COUNT } from './story/levels.ts';
import { lookAt } from './story/looks.ts';
import { glassGap, stationAt } from './story/path.ts';
import { Story } from './story/story.ts';
import { Eye, smooth, type ScreenSpot } from './ui/eye.ts';
import { Hud } from './ui/hud.ts';
import { Input } from './ui/input.ts';
import { Label, press } from './ui/label.ts';
import { Pace } from './ui/pace.ts';
import { Sheet } from './ui/sheet.ts';
import { WORDS, copyFor, entry, wayTo, type Hand } from './ui/words.ts';
import { S, outward } from './world/scale.ts';
import { buildWorld, type WorldData } from './world/worker.ts';

const $ = <T extends Element>(q: string): T => document.querySelector(q) as T;
const params = new URLSearchParams(location.search);
const canvas = $<HTMLCanvasElement>('#view');
const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const hand: Hand = matchMedia('(hover: none) and (pointer: coarse)').matches ? 'touch' : 'mouse';

const tongue = new Tongue();
const sheet = new Sheet(tongue);
tongue.put($('title'), WORDS.title);
tongue.put(canvas, WORDS.view, 'aria-label');

/** 走完或跳过引导的人，下次可以直接开始 */
const GUIDED = 'osd.guided';
const guided = {
  get: () => {
    try {
      return localStorage.getItem(GUIDED) !== null;
    } catch {
      return false;
    }
  },
  set: () => {
    try {
      localStorage.setItem(GUIDED, '1');
    } catch {
      // 存不下来，下次就再讲一遍
    }
  },
};

function build(): Promise<WorldData> {
  return new Promise((resolve) => {
    const here = () => window.setTimeout(() => resolve(buildWorld()), 30);
    try {
      const w = new Worker(new URL('./world/worker.ts', import.meta.url), { type: 'module' });
      w.onmessage = (e: MessageEvent<WorldData>) => {
        resolve(e.data);
        w.terminate();
      };
      w.onerror = here;
      w.postMessage(0);
    } catch {
      here();
    }
  });
}

const paint = () => new Promise((r) => requestAnimationFrame(() => window.setTimeout(r, 0)));

async function start(): Promise<void> {
  sheet.loading(WORDS.building, 0.08);
  const world = await build();
  sheet.loading(WORDS.glass, 0.34);
  await paint();
  const dev = params.has('dev');
  const number = (key: string, missing?: number) => (params.has(key) ? Number(params.get(key)) : missing);
  const engine = await Engine.create(canvas, world, {
    exact: dev,
    shadowSize: dev ? 1536 : undefined,
    bake: number('ao', dev ? 0 : undefined),
    sky: number('sky', dev ? 2048 : undefined),
    onProgress: (k) => sheet.loading(WORDS.light, 0.46 + 0.5 * k),
  });
  await engine.warm();

  const pace = new Pace(Math.min(2, window.devicePixelRatio || 1), number('dpr') ?? 1.5);
  const hud = new Hud(tongue);
  const sound = new Sound();
  // 系统要求减弱动态效果时，直接停在第一只浮球前，之后由访客自己往前滚
  const opening = still ? -0.001 : undefined;
  const story = new Story(
    {
      caption: (text, seconds) => {
        if (!guide.lesson) hud.caption(text, seconds);
      },
      verdict: (level, v) => {
        if (level % COUNT === 0) hud.clear();
        hud.enter(entry(level, v), v.kind === 'found');
        if (v.kind === 'missed') return;
        sound.chime(level);
        if (level % COUNT < COUNT - 3) hud.mark(3.4);
      },
      crossed: () => sound.cross(),
      lanterns: (at) => engine.lamps.place(at),
    },
    opening,
  );
  story.paused = still;
  story.halt = true;
  const guide = new Guide(story, guided.set);
  // 开场离第一站只有一秒多，不算在路上
  let began = false;

  const setCompare = (on: boolean) => {
    story.comparing = on;
    story.touch();
  };
  const setPause = (on: boolean) => {
    story.paused = on;
    pause.setAttribute('aria-pressed', String(on));
    tongue.put(pause, on ? WORDS.go : WORDS.pause);
  };
  const setSound = async () => {
    const on = await sound.toggle();
    soundButton.setAttribute('aria-pressed', String(on));
    tongue.put(soundButton, on ? WORDS.soundOn : WORDS.soundOff);
  };
  const openGuide = () => {
    setCompare(false);
    sheet.show();
    settle();
  };

  const input = new Input(canvas, {
    travel: (v) => {
      if (story.station === null && v > 0) guide.hurried = true;
      story.wheel(v);
    },
    look: (dx, dy) => eye.look(dx, dy),
    pick: (x, y) => {
      const at = story.station;
      if (at === null && began) hud.tap(x, y, WORDS.nothing);
      if (at === null || story.verdicts.has(at)) return;
      const hit = story.targets(at).some((t) => {
        const s = eye.project(t.at, t.r);
        return s !== null && Math.hypot(s.x - x, s.y - y) < Math.max(26, s.r * 1.15);
      });
      if (hit) {
        story.spot(at, 'visitor');
        return;
      }
      sound.knock();
      guide.miss();
      hud.tap(x, y, WORDS.same);
    },
    compare: setCompare,
    pause: () => setPause(!story.paused),
    sound: () => void setSound(),
    guide: openGuide,
    any: () => story.touch(),
  });
  const eye = new Eye(story, input, still);

  const label = new Label(tongue, {
    next: () => guide.next(),
    skip: () => guide.skip(),
    tell: () => story.spot(story.station ?? -1, 'story'),
    enter: () => {
      if (story.paused) setPause(false);
      story.enter();
    },
    compare: setCompare,
  });

  const tools = $<HTMLElement>('#tools');
  const pause = $<HTMLButtonElement>('#pause');
  const soundButton = $<HTMLButtonElement>('#sound');
  const other = $<HTMLButtonElement>('#other');
  tongue.put($('#guide'), WORDS.guide);
  tongue.put(soundButton, WORDS.soundOff);
  tongue.put(other, WORDS.other);
  tongue.put(other, { en: 'zh-CN', zh: 'en' }, 'lang');
  setPause(still);
  press($('#guide'), openGuide);
  press(pause, () => setPause(!story.paused));
  press(soundButton, () => void setSound());
  press(other, () => tongue.use(tongue.lang === 'en' ? 'zh' : 'en'));

  /** 界面盖住哪边，画面就往另一边让 */
  const makeRoom = () => {
    const [w, h] = [window.innerWidth, window.innerHeight];
    if (sheet.open) {
      // 横在下边时，上面只露出一条，浮球得抬到那里
      const { left, foot } = sheet.cover();
      eye.room = [left, foot && foot + 0.2];
      return;
    }
    const box = label.box();
    const { reach, foot } = eye.sea;
    if (!box) {
      eye.room = [0, 0];
    } else if (box.width > w * 0.7) {
      // 标签横在下边：抬到浮球刚好不被挡住
      eye.room = [0, Math.max(0, 2 * (1 - (box.top - 16) / h) - 0.39)];
    } else {
      // 标签缩在左下角：盖到球里那圈海，才往右让
      const over = box.top < foot ? box.right + 24 - (w / 2 - reach) : 0;
      eye.room = [Math.min(Math.max(0, over), Math.max(0, w / 2 - reach)) / (w / 2), 0];
    }
  };
  /** 说明页开合时，场景跟着停或走 */
  const settle = () => {
    story.halt = sheet.open;
    input.enabled = !sheet.open;
    tools.hidden = sheet.open;
    if (sheet.open) hud.hush();
    makeRoom();
  };

  let develop = 0;
  let drift = 2;
  let fresh = true;
  sheet.onResume = settle;
  sheet.onStart = (withGuide) => {
    if (!fresh) {
      story.restart(opening);
      eye.reset();
      hud.clear();
      develop = 0;
      began = false;
    }
    fresh = false;
    setPause(still);
    if (withGuide) guide.begin();
    else guide.skip();
    settle();
  };

  const fit = () => {
    engine.resize(window.innerWidth, window.innerHeight, pace.dpr);
    makeRoom();
  };
  fit();
  window.addEventListener('resize', fit);

  const step = (dt: number): Frame => {
    story.advance(dt);
    if (!sheet.open) guide.advance(dt);
    eye.lead = guide.lead;
    eye.move(dt);
    const { pose } = story;
    const { inside, outside } = glassGap(pose);
    const look = lookAt(pose.trip + pose.t);
    drift += dt * (0.006 + 0.02 * look.wind);
    const gap = Math.min(Math.abs(inside), Math.abs(outside));
    return {
      level: pose.level,
      view: eye.view,
      look,
      focus: eye.focusAt,
      aperture: eye.aperture,
      clocks: [story.clock(pose.level - 1), story.clock(pose.level), story.clock(pose.level + 1)],
      features: (l) => story.features(l),
      you: eye.you,
      aim: eye.aim,
      giant: story.giant(),
      glassOut: smooth(0.4, 9, outside),
      glassIn: smooth(0, 12, inside),
      develop,
      pass: Math.exp(-Math.pow(gap / 3.2, 2)),
      clearance: Math.min(Math.abs(outside) * S, inside > 0 ? inside : Infinity),
      drift,
      lean: pace.lean,
    };
  };

  let shown = '';
  const overlay = (dt: number) => {
    const at = story.station;
    const card = sheet.open ? null : guide.card;
    began ||= at !== null;
    const twins = card?.kind === 'twins';
    const targets = twins ? story.landmarks() : at !== null && !sheet.open ? story.targets(at) : [];
    let spots: (ScreenSpot | null)[] = targets.map((t) => eye.project(t.at, t.r));
    // 引导里一直点不中，就在它周围画个大圈
    const narrow = guide.narrow && spots.length > 0;
    if (narrow) spots = [spots[0] && { ...spots[0], r: spots[0].r * 3 }];
    if (twins || narrow) hud.mark(0.8);
    hud.update(dt, spots, twins || narrow);
    const comparing = story.comparing && at !== null && !sheet.open;
    hud.swap(comparing ? eye.project(outward([0, 40, 0]), 1) : null, story.swapped);
    const leg = card || sheet.open || !began ? null : story.leg;
    hud.way(leg && wayTo(leg.to, !guide.hurried, story.paused, hand), leg?.done ?? 0);

    const key = card ? `${card.kind} ${'level' in card ? card.level : ''}` : '';
    label.show(key, card && copyFor(card, story, hand), {
      lesson: guide.lesson !== null && card?.kind !== 'inside',
      nudge: guide.nudge,
      note: story.shove > 0.12 ? WORDS.shove : null,
    });
    if (card) hud.hush();
    if (key !== shown) makeRoom();
    shown = key;
    canvas.classList.toggle('pickable', at !== null && !story.verdicts.has(at) && !input.dragging);
  };

  if (dev) {
    Object.assign(window, { __osd: { story, guide, sheet, eye, engine, step, overlay, fit, stationAt } });
    sheet.ready(guided.get());
    document.title = 'ready';
    return;
  }

  engine.rehearse(step(0));
  sheet.loading(WORDS.light, 1);
  let ready = false;
  let last = performance.now();
  const loop = (now: number) => {
    requestAnimationFrame(loop);
    if (!pace.tick(now)) return;
    const ms = now - last;
    last = now;
    const dt = Math.min(0.05, ms / 1000);
    develop = Math.min(1, develop + Math.min(0.5, ms / 1000) / 3.6);
    engine.render(step(dt));
    overlay(dt);
    if (!ready && develop > 0.3) {
      ready = true;
      sheet.ready(guided.get());
    }
    sound.update(dt, {
      depth: smooth(0, 60, glassGap(story.pose).inside),
      speed: story.station === null ? 1 + Math.abs(story.boost) * 0.2 : 0.15,
      wind: lookAt(story.pose.trip + story.pose.t).wind,
      sea: 0.6,
    });
    if (pace.report(ms, now) !== null) fit();
  };
  requestAnimationFrame(loop);
}

start().catch((e: unknown) => {
  console.error(e);
  sheet.fail(e instanceof Error && /webgl/i.test(e.message) ? WORDS.noWebgl : WORDS.failed);
});
