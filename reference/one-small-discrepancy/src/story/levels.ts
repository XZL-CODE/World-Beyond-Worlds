/**
 * 八层世界里各有什么，以及画面上出现的文字。
 * 第 k 层的世界里已经有前 k 个差别；第 k 个差别被指出来之后，才在第 k 层长出来。
 */
import type { Line } from '../lang.ts';
import type { Features } from '../render/slot.ts';
import { PLACES } from '../world/island/terrain.ts';
import { LIGHT_AT } from '../world/island/lighthouse.ts';
import { whaleAt } from '../world/island/whale.ts';
import type { V3 } from '../world/scale.ts';

interface Level {
  /** 记在账上的名字 */
  label: Line;
  /** 停在浮球前的提示 */
  ask: Line;
  /** 触屏上换一种说法 */
  askTouch?: Line;
  /** 指出来之后的一句 */
  found: Line;
  /** 访客没动手、由剧情指出来时的一句，缺省同 found */
  shown?: Line;
  /** 没指出来、已经进到里面时的一句 */
  missed: Line;
  /** 差别所在的位置与可点范围（米），随时间变化 */
  spot: (t: number) => { at: V3; r: number };
  /** 在外面长出来需要几秒 */
  grow: number;
  /** 长出来之后再停几秒才走，缺省 5 */
  stay?: number;
}

const still = (at: V3, r: number) => () => ({ at, r });

const EMPTY: Line = {
  en: 'Nothing on it yet. The afternoon is free.',
  zh: '上面还什么都没有，整个下午都空着。',
};
const LOOKED: Line = {
  en: 'One for every place you looked on the way down.',
  zh: '这一路你看过的每个地方，都立了一盏。',
};

export const STORY: Level[] = [
  {
    label: { en: 'a tree', zh: '一棵树' },
    ask: {
      en: 'There is an island in this float. It is almost the same one.',
      zh: '这只浮球里也有一座岛，和外面这座几乎一样。',
    },
    found: { en: 'Correct. That was the easy one, so no compliments yet.', zh: '对了。这一处最容易，先不夸。' },
    shown: { en: 'The small one had it first.', zh: '小岛上先有的。' },
    missed: {
      en: 'You went past a tree. The big island still doesn’t have one.',
      zh: '你错过了一棵树，外面的大岛上还是没有。',
    },
    spot: still([13.4, 18.4, -4.6], 5.5),
    grow: 6,
  },
  {
    label: { en: 'a missing rock', zh: '少了一块石头' },
    ask: {
      en: 'The tree is on both now. Something else isn’t.',
      zh: '树，两边都有了。还有一样东西，只有一边有。',
    },
    found: {
      en: 'Sixty tonnes, and everyone walked around it. From out here it’s 1.8 grams.',
      zh: '六十吨重，人人都绕着走。从外面看，它只有 1.8 克。',
    },
    missed: {
      en: 'The rock is gone in here. Out there, people still walk around it.',
      zh: '这里面的石头已经没了，外面的人还在绕着它走。',
    },
    spot: still([PLACES.boulder.x, 3.2, PLACES.boulder.z], 3.6),
    grow: 4.5,
  },
  {
    label: { en: 'a bridge', zh: '一座桥' },
    ask: {
      en: 'Same rock, same sea. How did the small one end up different?',
      zh: '石头一样，海也一样。小岛是怎么变得不一样的？',
    },
    found: { en: 'Not in the brief. Keeping it.', zh: '需求里没写这座桥。留着吧。' },
    missed: {
      en: 'Someone added a bridge without asking. You didn’t notice. It’s good, though.',
      zh: '有人没打招呼就加了一座桥，你没发现。不过修得挺好。',
    },
    spot: still([-20, 4.6, -0.8], 11),
    grow: 7,
  },
  {
    label: { en: 'a whale', zh: '一头鲸' },
    ask: { en: 'The islands match. You checked the islands.', zh: '两座岛完全一样。你看的是岛。' },
    found: { en: 'Everyone assumed the water was empty.', zh: '大家都以为海里什么也没有。' },
    missed: { en: 'There is a whale. Nobody had asked about the water.', zh: '海里有一头鲸。没有人问过海里的事。' },
    spot: (t) => ({ at: whaleAt(t).at, r: 7 }),
    grow: 4,
    stay: 10,
  },
  {
    label: { en: 'a light', zh: '一盏灯' },
    ask: { en: 'It’s getting dark at the same speed on both.', zh: '两边的天，暗得一样快。' },
    found: {
      en: 'It won awards. Until tonight nobody had switched it on.',
      zh: '这座灯塔得过奖。今晚之前，没有人开过它的灯。',
    },
    missed: {
      en: 'The lighthouse works in here. Outside, it’s still only admired.',
      zh: '这里面的灯塔是亮的。外面那座，还只是受人称赞。',
    },
    // 点灯和点整座塔都算
    spot: still([LIGHT_AT[0], LIGHT_AT[1] - 5, LIGHT_AT[2]], 10),
    grow: 3,
  },
  {
    label: { en: 'lanterns', zh: '灯笼' },
    ask: {
      en: 'These weren’t placed by anyone. Look at where they are.',
      zh: '这些不是谁特意摆的。看看它们都在哪儿。',
    },
    // 有几盏是照着小路补的，就如实说几盏，见 lanternLine
    found: LOOKED,
    missed: LOOKED,
    spot: still([1.5, 3.6, 18], 26),
    grow: 9,
  },
  {
    label: { en: 'you', zh: '你' },
    ask: { en: 'Now they really are identical. Move your pointer.', zh: '现在两座岛真的一模一样了。动一动鼠标。' },
    askTouch: {
      en: 'Now they really are identical. Slide a finger across the small one.',
      zh: '现在两座岛真的一模一样了。用手指在小岛上划一划。',
    },
    found: {
      en: 'The only thing in there that isn’t out here is you, looking.',
      zh: '里面有、外面没有的，只有正在看的你。',
    },
    missed: { en: 'That light is you. It has been following you the whole time.', zh: '那团光就是你，它一直跟着你。' },
    spot: still([0, 6, 0], 60),
    grow: 4,
  },
  {
    label: { en: 'everything', zh: '什么都没了' },
    ask: { en: 'Snow on both. Check the small one again.', zh: '两边都在下雪。再看看小的那座。' },
    found: EMPTY,
    missed: EMPTY,
    spot: still([0, 6, 0], 60),
    grow: 8,
  },
];

export const COUNT = STORY.length;
/** 需要特别照看的两个差别 */
export const WHALE = 3;
export const LANTERNS = 5;

/** 每穿过一次玻璃，人就缩小 320 倍（按身高 1.7 米算）。最后两层没有话 */
export const SHRINK: Line[] = [
  {
    en: 'You are now 5 millimetres tall. Or nothing changed. From in here there’s no test.',
    zh: '你现在 5 毫米高。也可能什么都没变，从里面没法验证。',
  },
  {
    en: 'You are 17 micrometres tall. The path was easier to clear at this size.',
    zh: '你现在 17 微米高。到了这个尺寸，路倒是好清了。',
  },
  {
    en: 'You are 52 nanometres tall, about the size of a small virus.',
    zh: '你现在 52 纳米高，和一个小病毒差不多大。',
  },
  { en: 'You are about as tall as an atom.', zh: '你现在和一个原子差不多高。' },
  { en: 'You are smaller than an atom. The view hasn’t suffered.', zh: '你现在比原子还小。风景倒没受影响。' },
  {
    en: 'You are about as tall as a proton. The number has stopped being useful.',
    zh: '你现在和一个质子差不多高。这个数字已经没什么用了。',
  },
];

/** 灯笼那一层的话：多少盏真的立在看过的地方，如实报数 */
export function lanternLine(seen: number, total: number): Line {
  const rest = total - seen;
  if (rest <= 0) return LOOKED;
  const others =
    rest === 1 ? { en: 'The other one is', zh: '另外一盏' } : { en: `The other ${rest} are`, zh: `另外 ${rest} 盏` };
  return {
    en: `${seen} of these mark a place you looked at. ${others.en} just the path.`,
    zh: `其中 ${seen} 盏立在你看过的地方，${others.zh}只是照路的。`,
  };
}

const mod = (n: number, m: number) => ((n % m) + m) % m;
const clamp = (v: number) => Math.min(1, Math.max(0, v));

/** 第 level 层世界的内容；g 是这一层自己的差别长到了几成 */
export function featuresAt(level: number, g: number): Features {
  const k = mod(level, COUNT);
  const has = (d: number) => (k > d ? 1 : k === d ? g : 0);
  // 最后一层：指出来之后，外面的一切也慢慢退掉
  const keep = k === COUNT - 1 ? 1 - g : 1;
  return {
    maple: has(0) * keep,
    boulder: k === COUNT - 1 ? g : 1 - has(1),
    bridge: has(2) * keep,
    whale: has(3) * keep,
    whaleTime: 0,
    lamp: has(4) * clamp(keep * 2 - 1),
    lanterns: has(5) * keep,
    you: has(6) * keep,
    // 里面的世界没有巨石，它就在这一层的码头上
    pebble: k >= 1 && k < COUNT - 1 ? 1 : 0,
  };
}
