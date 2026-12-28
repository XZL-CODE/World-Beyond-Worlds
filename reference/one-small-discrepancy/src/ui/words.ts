/** 界面上的话，两种语言并排写。开始页的正文不会变，直接写在 index.html 里。 */
import type { Line } from '../lang.ts';
import { LESSONS, type Card, type Lesson } from '../story/guide.ts';
import { COUNT, STORY } from '../story/levels.ts';
import type { Story, Verdict } from '../story/story.ts';

/** 访客用什么操作，决定说「点击」还是「轻点」 */
export type Hand = 'mouse' | 'touch';

export const WORDS = {
  title: { en: 'One small discrepancy', zh: '一处小小的不同' },
  view: {
    en: 'An island at sea, and a glass float with the same island inside it',
    zh: '海上的一座岛，和一只装着同一座岛的玻璃浮球',
  },
  building: { en: 'Raising the island', zh: '正在把岛抬出海面' },
  glass: { en: 'Blowing the glass', zh: '正在吹玻璃' },
  light: { en: 'Letting the light in', zh: '正在放光进来' },
  noWebgl: {
    en: 'This needs WebGL 2, and the browser wouldn’t start it.',
    zh: '这个页面要用 WebGL 2，当前的浏览器没能启动它。',
  },
  failed: { en: 'The scene failed to start. Reloading usually helps.', zh: '场景没能启动，刷新一下通常就好。' },
  start: { en: 'Start', zh: '开始' },
  resume: { en: 'Continue', zh: '继续' },
  guided: { en: 'Start with the guide', zh: '带引导开始' },
  over: { en: 'Start over with the guide', zh: '从头开始，带引导' },
  guide: { en: 'Guide', zh: '玩法' },
  pause: { en: 'Pause', zh: '暂停' },
  go: { en: 'Resume', zh: '继续' },
  soundOff: { en: 'Sound off', zh: '声音：关' },
  soundOn: { en: 'Sound on', zh: '声音：开' },
  /** 按钮上写的是另一种语言，看不懂当前语言的人才找得到 */
  other: { en: '中文', zh: 'English' },
  ledger: { en: 'What was different', zh: '找到过的不同' },
  small: { en: 'small island', zh: '小岛' },
  big: { en: 'big island', zh: '大岛' },
  same: { en: 'Same on both', zh: '两边一样' },
  nothing: { en: 'Nothing to find here. The next float is ahead.', zh: '这一路没有要找的，下一只浮球在前面。' },
  shove: { en: 'Keep scrolling to skip this one', zh: '继续滚动，就跳过这一处' },
  missed: { en: 'missed', zh: '错过了' },
  shown: { en: 'shown', zh: '没找到' },
  compare: { en: 'Hold to compare', zh: '按住比较' },
  space: { en: 'Space', zh: '空格' },
  tell: { en: 'Show me', zh: '告诉我' },
  enter: { en: 'Go in', zh: '走进去' },
  skip: { en: 'Skip the guide', zh: '跳过引导' },
} satisfies Record<string, Line>;

const FASTER: Record<Hand, Line> = {
  mouse: { en: ' Scroll to go faster, drag to look around.', zh: '滚动可以走快些，拖动可以四处看。' },
  touch: { en: ' Swipe up to go faster, sideways to look around.', zh: '上划可以走快些，左右划可以四处看。' },
};

const PAUSED: Record<Hand, Line> = {
  mouse: { en: 'Paused. Scroll, or press P, to move on.', zh: '已暂停。滚动，或者按 P，继续往前走。' },
  touch: { en: 'Paused. Swipe up, or tap Resume, to move on.', zh: '已暂停。上划，或者点“继续”，继续往前走。' },
};

/** 在路上时的一行字：去哪儿，怎么走。to 是下一站，tip 表示还没试过走快些 */
export function wayTo(to: number, tip: boolean, paused: boolean, hand: Hand): Line {
  if (paused) return PAUSED[hand];
  const n = (to % COUNT) + 1;
  const going =
    n === 1
      ? { en: 'On the way back to the first float.', zh: '正在回到第一只浮球。' }
      : { en: `On the way to float ${n} of ${COUNT}.`, zh: `正在去第 ${n} 只浮球，共 ${COUNT} 只。` };
  return tip ? { en: going.en + FASTER[hand].en, zh: going.zh + FASTER[hand].zh } : going;
}

/** 一张标签上的全部内容 */
export interface Copy {
  /** 第几课、第几处 */
  count: Line;
  title: Line;
  say: Line;
  /** 「下一步」一类的按钮，不写就没有 */
  next?: Line;
  compare?: boolean;
  tell?: boolean;
  enter?: boolean;
}

const LESSON: Record<Exclude<Lesson, 'enter'>, Record<Hand, Omit<Copy, 'count'>>> = {
  twins: both({
    title: { en: 'The same island, twice', zh: '同一座岛，一大一小' },
    say: {
      en: 'There’s a small island inside the glass and a big one behind it. The small one is a copy, right down to the lighthouse.',
      zh: '玻璃里有一座小岛，背后有一座大岛。小岛是照着大岛做的，连灯塔都一样。',
    },
    next: { en: 'Next', zh: '下一步' },
  }),
  blink: {
    mouse: {
      title: { en: 'But one thing is different', zh: '但有一处不一样' },
      say: {
        en: 'Hold Space, or this button, and watch the small island. It switches between the two versions, so whatever blinks is the difference.',
        zh: '按住空格，或者按住这个按钮，盯着小岛看。它会在两种样子之间切换，在闪的就是不同的地方。',
      },
      compare: true,
    },
    touch: {
      title: { en: 'But one thing is different', zh: '但有一处不一样' },
      say: {
        en: 'Hold this button and watch the small island. It switches between the two versions, so whatever blinks is the difference.',
        zh: '按住这个按钮，盯着小岛看。它会在两种样子之间切换，在闪的就是不同的地方。',
      },
      compare: true,
    },
  },
  point: {
    mouse: {
      title: { en: 'Click what was blinking', zh: '点一下刚才在闪的地方' },
      say: {
        en: 'It’s on the small island. You can hold Space again and click while it blinks.',
        zh: '就在小岛上。可以再按住空格，趁它在闪的时候点。',
      },
      compare: true,
      tell: true,
    },
    touch: {
      title: { en: 'Tap what was blinking', zh: '点一下刚才在闪的地方' },
      say: {
        en: 'It’s on the small island. If you missed it, hold the button and look again.',
        zh: '就在小岛上。没看清的话，再按住按钮看一遍。',
      },
      compare: true,
      tell: true,
    },
  },
  inside: {
    mouse: {
      title: { en: 'You’re on the small island now', zh: '你现在就在那座小岛上' },
      say: {
        en: 'You’re 5 millimetres tall, so it looks full size. Its jetty has a float too, with another difference inside. Drag to look around, scroll to get there faster.',
        zh: '你缩到了 5 毫米高，所以它看着和大岛一样大。它的码头边也有一只浮球，里面又有一处不同。拖动可以四处看，滚动可以走快些。',
      },
      next: { en: 'Got it', zh: '知道了' },
    },
    touch: {
      title: { en: 'You’re on the small island now', zh: '你现在就在那座小岛上' },
      say: {
        en: 'You’re 5 millimetres tall, so it looks full size. Its jetty has a float too, with another difference inside. Swipe sideways to look around, up to get there faster.',
        zh: '你缩到了 5 毫米高，所以它看着和大岛一样大。它的码头边也有一只浮球，里面又有一处不同。左右划可以四处看，上划可以走快些。',
      },
      next: { en: 'Got it', zh: '知道了' },
    },
  },
};

function both(copy: Omit<Copy, 'count'>): Record<Hand, Omit<Copy, 'count'>> {
  return { mouse: copy, touch: copy };
}

const lesson = (which: Lesson): Line => {
  const n = LESSONS.indexOf(which) + 1;
  return { en: `Guide, step ${n} of ${LESSONS.length}`, zh: `新手引导，第 ${n} 步，共 ${LESSONS.length} 步` };
};

const nth = (level: number): Line => {
  const n = (level % COUNT) + 1;
  return { en: `${n} of ${COUNT}`, zh: `第 ${n} 处，共 ${COUNT} 处` };
};

const join = (a: Line, b: Line): Line => ({ en: `${a.en}, ${b.en}`, zh: `${a.zh}，${b.zh}` });

const upper = ({ en, zh }: Line): Line => ({ en: en[0].toUpperCase() + en.slice(1), zh });

/** 用了多久，或者怎么没找到 */
export function outcome(v: Verdict): Line {
  if (v.kind !== 'found') return WORDS[v.kind];
  const t = v.seconds.toFixed(1);
  return { en: `${t} s`, zh: `${t} 秒` };
}

/** 账上的一行 */
export const entry = (level: number, v: Verdict): Line => join(STORY[level % COUNT].label, outcome(v));

export function copyFor(card: Card, story: Story, hand: Hand): Copy {
  switch (card.kind) {
    case 'twins':
    case 'blink':
    case 'point':
    case 'inside':
      return { count: lesson(card.kind), ...LESSON[card.kind][hand] };
    case 'enter':
      return {
        count: lesson('enter'),
        title:
          card.by === 'found'
            ? { en: 'That’s it: a tree', zh: '就是它：一棵树' }
            : { en: 'It was a tree', zh: '是一棵树' },
        say:
          hand === 'mouse'
            ? {
                en: 'Watch the big island grow the same one. Then scroll down to go in through the glass.',
                zh: '看，背后的大岛也在长出同一棵。看完向下滚动，穿过玻璃走进去。',
              }
            : {
                en: 'Watch the big island grow the same one. Then swipe up to go in through the glass.',
                zh: '看，背后的大岛也在长出同一棵。看完向上划，穿过玻璃走进去。',
              },
        enter: true,
      };
    case 'ask': {
      const { ask, askTouch } = STORY[card.level % COUNT];
      return {
        count: nth(card.level),
        title:
          hand === 'mouse'
            ? { en: 'Find what’s different, then click it', zh: '找出不同，点一下它' }
            : { en: 'Find what’s different, then tap it', zh: '找出不同，点一下它' },
        say: (hand === 'touch' && askTouch) || ask,
        compare: true,
        tell: true,
      };
    }
    case 'answer':
      return {
        count: join(nth(card.level), outcome(card.verdict)),
        title: upper(STORY[card.level % COUNT].label),
        say: story.line(card.level, card.verdict.kind),
        enter: true,
      };
    case 'sum':
      return {
        count: { en: 'That’s the whole loop', zh: '走完一圈了' },
        title:
          card.found === COUNT
            ? { en: `All ${COUNT}. Suspicious.`, zh: `${COUNT} 处全中，可疑。` }
            : { en: `You found ${card.found} of ${COUNT}`, zh: `${COUNT} 处不同，你找到了 ${card.found} 处` },
        say: {
          en: 'The last float held the first island, so you’re back where you started. Go round again and the differences are the same ones.',
          zh: '最后一只浮球里装的就是最开始那座岛，所以你又回到了起点。再走一圈，还是那八处不同。',
        },
        next: { en: 'Go round again', zh: '再走一圈' },
      };
  }
}
