import assert from 'node:assert/strict';
import { test } from 'node:test';
import { LOOKS, lookAt } from '../src/story/looks.ts';
import { COUNT, LANTERNS, SHRINK, STORY, WHALE, featuresAt, lanternLine } from '../src/story/levels.ts';
import { stationAt } from '../src/story/path.ts';
import { Story, type StoryEvents, type Verdict } from '../src/story/story.ts';
import { whaleAt } from '../src/world/island/whale.ts';
import { S, type V3 } from '../src/world/scale.ts';

const KEYS = ['maple', 'boulder', 'bridge', 'whale', 'lamp', 'lanterns', 'you'] as const;

/** 静默的事件接收器，记下判定结果和说过的话 */
function recorder() {
  const verdicts: [number, Verdict][] = [];
  const said: string[] = [];
  let planted = 0;
  const on: StoryEvents = {
    caption: (text) => said.push(text.en),
    verdict: (level, v) => verdicts.push([level, v]),
    crossed: () => undefined,
    lanterns: (at) => {
      planted = at.length;
    },
  };
  return { on, verdicts, said, planted: () => planted };
}

/** 走这么多秒，每一帧做一件事 */
function run(story: Story, seconds: number, each?: () => void): void {
  for (let i = 0; i < Math.round(seconds * 30); i++) {
    each?.();
    story.advance(1 / 30);
  }
}

/** 停在第 level 只浮球前的剧情 */
function parked(level: number, on = recorder().on): Story {
  const story = new Story(on, stationAt(level) - 0.5);
  run(story, 3);
  assert.equal(story.station, level);
  return story;
}

test('前七层，球里与球外恰好差一样东西', () => {
  for (let level = 0; level < COUNT - 1; level++) {
    const a = featuresAt(level, 0);
    const b = featuresAt(level + 1, 0);
    const diff = KEYS.filter((k) => a[k] !== b[k]);
    assert.equal(diff.length, 1, `第 ${level} 层差了 ${diff.join('、')}`);
  }
});

test('指出来之后，外面长成和球里一样', () => {
  for (let level = 0; level < COUNT; level++) {
    const a = featuresAt(level, 1);
    const b = featuresAt(level + 1, 0);
    for (const k of KEYS) assert.equal(a[k], b[k], `第 ${level} 层的 ${k}`);
  }
});

test('一轮之后回到空岛', () => {
  for (const k of KEYS) assert.equal(featuresAt(COUNT, 0)[k], featuresAt(0, 0)[k]);
});

test('缩小之后的身高与比例一致', () => {
  const tall = (n: number, unit: number) => Number((1.7 * S ** n * unit).toPrecision(n === 1 ? 1 : 2));
  const says = (n: number, en: string, zh: string) => SHRINK[n].en.includes(en) && SHRINK[n].zh.includes(zh);
  assert.ok(says(0, `${tall(1, 1e3)} millimetres`, `${tall(1, 1e3)} 毫米`));
  assert.ok(says(1, `${tall(2, 1e6)} micrometres`, `${tall(2, 1e6)} 微米`));
  assert.ok(says(2, `${tall(3, 1e9)} nanometres`, `${tall(3, 1e9)} 纳米`));
  // 原子直径约 0.1 到 0.5 纳米，质子直径约 1.7 飞米
  assert.ok(says(3, 'an atom', '一个原子') && tall(4, 1e9) > 0.1 && tall(4, 1e9) < 0.5);
  assert.ok(says(4, 'smaller than an atom', '比原子还小') && tall(5, 1e9) < 0.05);
  assert.ok(says(5, 'a proton', '一个质子') && Math.abs(tall(6, 1e15) - 1.7) < 0.3);
});

test('灯笼有几盏是看出来的，如实报数', () => {
  assert.equal(lanternLine(40, 40), STORY[LANTERNS].found);
  assert.match(lanternLine(12, 39).en, /^12 of these .* The other 27 are/);
  assert.match(lanternLine(12, 39).zh, /12 盏.*27 盏/);
  assert.match(lanternLine(38, 39).en, /The other one is/);
});

test('时辰连续变化，换主光时光已经灭了', () => {
  assert.equal(LOOKS.length, COUNT);
  let prev = lookAt(0);
  for (let u = 0.01; u <= COUNT + 0.5; u += 0.01) {
    const q = lookAt(u);
    const light = Math.max(...q.sunCol, ...prev.sunCol);
    const swing = Math.abs(((((q.sun[0] - prev.sun[0] + 180) % 360) + 360) % 360) - 180);
    assert.ok(swing * light < 9, `u=${u.toFixed(2)} 主光突然转了 ${swing.toFixed(1)}°`);
    assert.ok(Math.abs(q.exposure - prev.exposure) < 0.09, `u=${u.toFixed(2)} 曝光跳变`);
    prev = q;
  }
  assert.deepEqual(lookAt(COUNT).sun[1], lookAt(0).sun[1]);
});

test('人走开了，每一站等上一分钟、替访客指出来，再继续走', () => {
  const r = recorder();
  const story = new Story(r.on);
  let t = 0;
  while (story.verdicts.size < 3 && t < 600) {
    story.advance(1 / 30);
    t += 1 / 30;
  }
  assert.deepEqual(
    r.verdicts.map(([level, v]) => [level, v.kind]),
    [
      [0, 'shown'],
      [1, 'shown'],
      [2, 'shown'],
    ],
  );
  assert.ok(t > 180 && t < 360, `三站用了 ${t.toFixed(0)} 秒`);
  const shown = story.line(0, 'shown');
  assert.ok(!/correct/i.test(shown.en) && !shown.zh.includes('对了'), '没动手就不该说答对了');
});

test('一直有动作，就一直等着', () => {
  const story = parked(0);
  run(story, 200, () => story.touch());
  assert.equal(story.station, 0);
  assert.equal(story.verdicts.size, 0);
});

test('自己指出来会记下用时，并让外面开始生长', () => {
  const r = recorder();
  const story = parked(0, r.on);
  story.comparing = true;
  story.spot(0, 'visitor');
  const v = r.verdicts[0][1];
  assert.equal(v.kind, 'found');
  assert.match(story.line(0, v.kind).en, /correct/i);
  assert.ok(v.kind === 'found' && v.seconds > 0 && v.seconds < 5);
  assert.equal(story.comparing, false, '接下来该看外面，比较自动松开');
  assert.equal(story.features(0).maple, 0);
  for (let i = 0; i < 300; i++) story.advance(1 / 30);
  assert.equal(story.features(0).maple, 1);
});

test('不看就往里冲，记作错过；外面保持原样', () => {
  const r = recorder();
  const story = parked(0, r.on);
  for (let i = 0; i < 240 && story.pose.level === 0; i++) {
    story.wheel(2);
    story.advance(1 / 30);
  }
  assert.equal(story.pose.level, 1);
  assert.deepEqual(r.verdicts, [[0, { kind: 'missed' }]]);
  assert.equal(story.features(0).maple, 0);
});

test('滚得再快也会在下一站停下，触控板的余势带不过去', () => {
  const story = new Story(recorder().on, stationAt(0) + 30);
  let push = 1.6;
  // 松手后，触控板还会继续送来越来越小的滚动
  run(story, 6, () => {
    story.wheel(push);
    push *= 0.985;
  });
  assert.equal(story.station, 1);
  run(story, 5);
  assert.equal(story.station, 1);
  assert.ok(Math.abs(story.s - stationAt(1)) < 0.05);
});

test('没指出来时，滚一两下只是凑近看看，松手就退回去；接着滚才会跳过', () => {
  const story = parked(1);
  for (let i = 0; i < 2; i++) {
    story.wheel(1.3);
    run(story, 0.3);
  }
  assert.ok(story.s > stationAt(1) + 0.1 && story.shove > 0.1 && story.shove < 0.5);
  run(story, 6);
  assert.equal(story.station, 1);
  assert.ok(Math.abs(story.s - stationAt(1)) < 0.05);
  for (let i = 0; i < 14; i++) {
    story.wheel(1.3);
    run(story, 0.1);
  }
  run(story, 4);
  assert.equal(story.station, null);
});

test('指出来之后，滚一下或点「走进去」就走', () => {
  for (const act of [(s: Story) => s.wheel(1.3), (s: Story) => s.enter()]) {
    const story = parked(1);
    story.enter();
    run(story, 1);
    assert.equal(story.station, 1, '还没指出来，不能走');
    story.spot(1, 'visitor');
    run(story, 0.5);
    act(story);
    run(story, 3);
    assert.equal(story.station, null);
  }
});

test('说明页开着时人不动，海浪照旧', () => {
  const story = new Story(recorder().on, stationAt(1) + 20);
  story.halt = true;
  const [s, clock] = [story.s, story.clock(story.pose.level)];
  run(story, 4);
  assert.equal(story.s, s);
  assert.ok(story.clock(story.pose.level) > clock + 3);
});

test('从头开始，前面的都不算了', () => {
  const story = parked(0);
  story.spot(0, 'visitor');
  run(story, 20);
  assert.ok(story.features(0).maple === 1 && story.pose.level > 0);
  story.restart();
  assert.equal(story.features(0).maple, 0);
  assert.equal(story.verdicts.size, 0);
  assert.equal(story.pose.level, 0);
  run(story, 5);
  assert.equal(story.station, 0);
});

test('走完一轮，数得清自己找到了几处', () => {
  const story = parked(0);
  for (let level = 0; level < COUNT; level++) {
    for (let t = 0; story.station !== level && t < 90; t++) run(story, 1);
    story.spot(level, level % 3 === 0 ? 'visitor' : 'story');
    story.enter();
  }
  for (let t = 0; story.station !== COUNT && t < 90; t++) run(story, 1);
  assert.equal(story.score(COUNT), 3);
});

test('暂停时停在原地，滚轮仍然可以走', () => {
  const story = new Story(recorder().on, stationAt(0) + 20);
  story.paused = true;
  for (let i = 0; i < 120; i++) story.advance(1 / 30);
  const s = story.s;
  for (let i = 0; i < 60; i++) story.advance(1 / 30);
  assert.ok(Math.abs(story.s - s) < 1e-3);
  story.wheel(3);
  for (let i = 0; i < 60; i++) story.advance(1 / 30);
  assert.ok(story.s > s + 0.5);
});

test('灯笼的位置在看见它们之前就定好，都落在陆地上', () => {
  const r = recorder();
  const story = new Story(r.on, stationAt(4) - 12);
  for (let i = 0; i < 30 * 60 && r.planted() === 0; i++) story.advance(1 / 30);
  assert.ok(r.planted() >= 24, `只有 ${r.planted()} 盏`);
});

/** 目标相对画面中心的水平角度（度）与距离 */
function seen(story: Story, at: V3, turn = 0): { side: number; far: number } {
  const { cam, yaw } = story.pose;
  const side = ((Math.atan2(at[0] - cam[0], cam[2] - at[2]) - yaw - turn) * 180) / Math.PI;
  return { side: (((side % 360) + 540) % 360) - 180, far: Math.hypot(...at.map((v, i) => v - cam[i])) };
}

test('去鲸那一站的路上赶路或者停下，到站时它都浮在水面上', () => {
  const up = (story: Story) => {
    while (story.station !== WHALE) run(story, 0.1);
    run(story, 1);
    assert.ok(whaleAt(story.features(WHALE + 1).whaleTime).at[1] > -0.4);
  };
  const rushed = new Story(recorder().on, stationAt(WHALE - 1) + 12);
  while (rushed.station !== WHALE) {
    rushed.wheel(1);
    run(rushed, 0.05);
  }
  up(rushed);

  const stopped = new Story(recorder().on, stationAt(WHALE) - 5);
  stopped.paused = true;
  run(stopped, 40);
  stopped.paused = false;
  up(stopped);
});

test('鲸的三次露面都在画面里', () => {
  const story = new Story(recorder().on, stationAt(WHALE) - 14);
  const inner = () => whaleAt(story.features(WHALE + 1).whaleTime);
  const outer = () => whaleAt(story.features(WHALE).whaleTime);
  while (story.station !== WHALE) run(story, 0.1);
  // 停稳之后，球里那头浮在水面上等着被看见
  run(story, 3);
  assert.ok(inner().at[1] > -0.4);
  story.spot(WHALE, 'visitor');
  // 指出来之后，外面那头从浮球后面游过，转头看它时它在画面左半边
  let turn = 0;
  let tail = false;
  run(story, 13, () => {
    turn += (story.glance(0.72) - turn) * 0.03;
    if (!turn || outer().at[1] < -4) return;
    tail ||= outer().pitch > 0.9;
    const { side } = seen(story, outer().at, turn);
    if (Math.abs(story.glance(0.72) - turn) < 0.1) assert.ok(side < 0 && side > -38, `偏到了 ${side.toFixed(0)}°`);
  });
  assert.ok(tail, '没有举尾');
  // 进到球里之后，里面那头在镜头旁边浮上来
  while (story.s < stationAt(WHALE) + 30) run(story, 0.1);
  const { side, far } = seen(story, inner().at);
  assert.ok(inner().at[1] > -0.4 && Math.abs(side) < 15 && far < 20, `${side.toFixed(0)}° ${far.toFixed(0)} 米`);
});
