import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { Line } from '../src/lang.ts';
import { Guide, LESSONS, type Card, type Lesson } from '../src/story/guide.ts';
import { COUNT, SHRINK, STORY, lanternLine } from '../src/story/levels.ts';
import { stationAt } from '../src/story/path.ts';
import { Story } from '../src/story/story.ts';
import { WORDS, copyFor, entry, wayTo, type Hand } from '../src/ui/words.ts';

const quiet = {
  caption: () => undefined,
  verdict: () => undefined,
  crossed: () => undefined,
  lanterns: () => undefined,
};

/** 从开场点「开始」的一场，走到第一只浮球前 */
function visit() {
  let finished = 0;
  const story = new Story(quiet);
  const guide = new Guide(story, () => finished++);
  const run = (seconds: number) => {
    for (let i = 0; i < Math.round(seconds * 30); i++) {
      story.advance(1 / 30);
      guide.advance(1 / 30);
    }
  };
  return { story, guide, run, finished: () => finished };
}

const compare = (v: ReturnType<typeof visit>, seconds: number) => {
  v.story.comparing = true;
  v.run(seconds);
  v.story.comparing = false;
};

test('引导一步一步走，每一步都要访客自己做到', () => {
  const v = visit();
  const { story, guide, run } = v;
  guide.begin();
  assert.equal(guide.card?.kind, 'twins', '点了开始就有第一张');
  run(8);
  assert.equal(guide.card?.kind, 'twins', '不点下一步就一直讲这一课');
  guide.next();
  assert.equal(guide.card?.kind, 'blink');
  compare(v, 0.4);
  assert.equal(guide.card?.kind, 'blink', '碰一下不算，得看见它闪');
  compare(v, 1);
  assert.equal(guide.card?.kind, 'point');
  story.spot(0, 'visitor');
  run(0.1);
  assert.deepEqual(guide.card, { kind: 'enter', by: 'found' });
  run(40);
  assert.equal(guide.card?.kind, 'enter', '引导里不会自己走掉');
  story.enter();
  for (let t = 0; story.pose.level === 0 && t < 30; t++) run(1);
  assert.equal(guide.card?.kind, 'inside');
  guide.next();
  assert.equal(guide.card, null);
  assert.equal(v.finished(), 1);
  for (let t = 0; story.station !== 1 && t < 90; t++) run(1);
  assert.deepEqual(guide.card, { kind: 'ask', level: 1 });
});

test('用时从题目讲完算起', () => {
  const { story, guide, run } = visit();
  guide.begin();
  run(20);
  guide.next();
  run(3);
  story.spot(0, 'visitor');
  const verdict = story.verdicts.get(0);
  assert.ok(verdict?.kind === 'found' && Math.abs(verdict.seconds - 3) < 0.2);
});

test('随时可以跳过引导，跳过之后照常走', () => {
  for (const stop of LESSONS) {
    const v = visit();
    const { story, guide, run } = v;
    const at = (lesson: Lesson) => LESSONS.indexOf(stop) >= LESSONS.indexOf(lesson);
    guide.begin();
    run(4);
    if (at('blink')) guide.next();
    if (at('point')) compare(v, 2);
    if (at('enter')) story.spot(0, 'visitor');
    run(0.1);
    if (at('inside')) {
      story.enter();
      run(12);
    }
    assert.equal(guide.lesson, stop);
    guide.skip();
    assert.equal(guide.lesson, null);
    assert.equal(story.hold, false, '不再拦着');
    assert.equal(v.finished(), 1);
    if (!at('enter')) assert.deepEqual(guide.card, { kind: 'ask', level: 0 });
  }
});

test('没指出来就冲进去，引导接着讲里面的事', () => {
  const { story, guide, run } = visit();
  guide.begin();
  run(4);
  for (let i = 0; i < 300 && story.pose.level === 0; i++) {
    story.wheel(2);
    run(1 / 30);
  }
  assert.equal(story.verdicts.get(0)?.kind, 'missed');
  assert.equal(guide.card?.kind, 'inside');
  assert.equal(story.hold, false);
});

test('一直点不中就把范围圈出来，一直不比较就提醒', () => {
  const v = visit();
  const { guide, run } = v;
  guide.begin();
  run(4);
  guide.next();
  compare(v, 2);
  assert.ok(!guide.narrow && !guide.nudge);
  guide.miss();
  guide.miss();
  assert.ok(guide.narrow && guide.nudge);
  guide.skip();

  const later = visit();
  later.run(5);
  assert.ok(!later.guide.nudge);
  later.run(14);
  assert.ok(later.guide.nudge);
});

test('走完一轮先看结果，点了再走下一轮', () => {
  const { story, guide, run } = visit();
  story.restart(stationAt(COUNT) - 1);
  for (let level = 0; level < COUNT; level++)
    story.verdicts.set(level, { kind: level < 5 ? 'found' : 'shown', seconds: 9 });
  run(4);
  assert.deepEqual(guide.card, { kind: 'sum', found: 5 });
  guide.next();
  assert.deepEqual(guide.card, { kind: 'ask', level: COUNT });
});

/** 所有会出现在画面上的话 */
function* lines(): Generator<[string, Line]> {
  const story = new Story(quiet);
  for (const [k, line] of Object.entries(WORDS)) if (k !== 'other') yield [k, line];
  for (const [n, line] of SHRINK.entries()) yield [`缩小 ${n}`, line];
  yield ['灯笼', lanternLine(12, 39)];
  yield ['灯笼，差一盏', lanternLine(38, 39)];
  const found = { kind: 'found', seconds: 12.34 } as const;
  const cards: Card[] = [
    ...(['twins', 'blink', 'point', 'inside'] as const).map((kind) => ({ kind })),
    { kind: 'enter', by: 'found' },
    { kind: 'enter', by: 'shown' },
    { kind: 'sum', found: 5 },
    { kind: 'sum', found: COUNT },
  ];
  for (let level = 0; level < COUNT; level++) {
    cards.push({ kind: 'ask', level });
    for (const verdict of [found, { kind: 'shown' }, { kind: 'missed' }] as const) {
      cards.push({ kind: 'answer', level, verdict });
      yield [`账目 ${level}`, entry(level, verdict)];
    }
  }
  for (const hand of ['mouse', 'touch'] as Hand[]) {
    for (const card of cards) {
      const { count, title, say, next } = copyFor(card, story, hand);
      for (const line of [count, title, say, next]) if (line) yield [`${card.kind}，${hand}`, line];
    }
    for (let to = 1; to <= COUNT; to++)
      for (const [tip, paused] of [
        [true, false],
        [false, false],
        [false, true],
      ])
        yield [`路上 ${to}`, wayTo(to, tip, paused, hand)];
  }
}

test('每句话两种语言都有，不混在一起，数字也一样', () => {
  const numbers = (s: string) => (s.match(/\d+(\.\d+)?/g) ?? []).sort().join(' ');
  let n = 0;
  for (const [where, { en, zh }] of lines()) {
    n++;
    assert.ok(en.length > 0 && !/[\u3000-\u9fff\uff00-\uffef]/.test(en), `${where}：${en}`);
    assert.ok(/[\u4e00-\u9fff]/.test(zh), `${where}：${zh}`);
    // 键名、术语和量词之外，中文里不该留着英文
    const left = zh.replace(/WebGL|\b[PMH]\b/g, '').match(/[A-Za-z]{2,}/);
    assert.equal(left, null, `${where}：${zh}`);
    assert.equal(numbers(zh), numbers(en), `${where}：${en} / ${zh}`);
  }
  assert.ok(n > 150, `只查到 ${n} 句`);
});

test('触屏上不提键盘和滚轮', () => {
  const story = new Story(quiet);
  for (let level = 0; level < COUNT; level++) {
    const { title, say } = copyFor({ kind: 'ask', level }, story, 'touch');
    assert.doesNotMatch(`${title.en} ${say.en}`, /click|scroll|space|pointer/i);
    assert.doesNotMatch(`${title.zh}${say.zh}`, /滚动|空格|鼠标/);
  }
  for (const kind of ['twins', 'blink', 'point', 'inside'] as const) {
    const { say } = copyFor({ kind }, story, 'touch');
    assert.doesNotMatch(say.en, /click|scroll|space/i);
    assert.doesNotMatch(say.zh, /滚动|空格|鼠标|拖动/);
  }
  assert.equal(STORY.filter((s) => s.askTouch).length, 1);
});
