/**
 * 一层世界。引擎里只有三个槽位：外面一层、当前层、球里那层；
 * 镜头每跨过一次玻璃，槽位就轮换一次，所以往里走多少层都不会增加开销。
 */
import {
  DepthTexture,
  FloatType,
  InstancedBufferGeometry,
  Matrix4,
  NearestFilter,
  RedFormat,
  Scene,
  Vector2,
  Vector3,
  Vector4,
  WebGLRenderTarget,
  type BufferGeometry,
  type Mesh,
  type RawShaderMaterial,
  type Texture,
} from 'three';
import { DOME_AT, SCOPE_AT } from '../world/island/observatory.ts';
import { LIGHT_AT } from '../world/island/lighthouse.ts';
import { STONE_SHAPES } from '../world/island/scatter.ts';
import { BLOWHOLE, onWhale, sinceBlow, whaleAt } from '../world/island/whale.ts';
import { DOME_R, FLOAT, GLASS_R, S, type V3 } from '../world/scale.ts';
import type { Assets } from './assets.ts';
import {
  FOLIAGE_FRAG,
  GRASS_PLACE,
  LEAF_PLACE,
  NEEDLE_PLACE,
  STONE_FRAG,
  STONE_SHADOW,
  STONE_VERT,
  foliageShadow,
  foliageVert,
} from './foliage.ts';
import {
  GLOW_SPRITE_FRAG,
  GLOW_VERT,
  GULL_FRAG,
  GULL_VERT,
  SMOKE_FRAG,
  SMOKE_VERT,
  SNOW_FRAG,
  SNOW_VERT,
  SPOUT_VERT,
} from './fx.ts';
import { DOME_FRAG, FLOAT_FRAG, GLASS_VERT } from './glass.ts';
import { PASS, material, mesh, u, type MaterialSpec, type Uniforms } from './gpu.ts';
import { GROUND_FRAG, GROUND_VERT } from './ground.ts';
import { GLOW_FRAG, SHADOW_FRAG, SHADOW_VERT, SOLID_FRAG, SOLID_VERT } from './solid.ts';
import { HULL_FRAG, HULL_VERT, WATER_FRAG, WATER_VERT } from './water.ts';

/** 阴影图覆盖的宽度与深度（米） */
export const SHADOW_SPAN = 104;
export const SHADOW_DEPTH = 190;

const f = (v: number) => (Number.isInteger(v) ? v.toFixed(1) : String(v));

export const FIELD_SPAN = '166.4';

const COMMON_DEFINES = {
  DOME_R: f(DOME_R),
  FLOAT_R: f(GLASS_R * S * 1.0008),
  FIELD_SPAN,
  SHADOW_SPAN: f(SHADOW_SPAN),
  SHADOW_DEPTH: f(SHADOW_DEPTH),
};

/** 这一层世界里有什么。0 = 没有，1 = 完整 */
export interface Features {
  maple: number;
  /** 1 = 在路中间，0 = 已被拿走 */
  boulder: number;
  bridge: number;
  whale: number;
  /** 鲸游到了哪一刻（秒），和这层世界的时钟分开走 */
  whaleTime: number;
  lamp: number;
  lanterns: number;
  /** 访客的光 */
  you: number;
  /** 码头上那颗小石子 */
  pebble: number;
}

/** 镜头相对这一层的位置 */
export interface Place {
  cam: V3;
  k: number;
  /** -1 外层巨物，0 当前层，1 球里 */
  role: -1 | 0 | 1;
  clock: number;
  outerClock: number;
  /** 外层的空气透视与淡出 0..∞ */
  giant: number;
  /** 球里的世界是否值得画出来 0..1 */
  reveal: number;
  /** 玻璃的显现程度 */
  glassOut: number;
  glassIn: number;
}

interface Weather {
  /** 0 白天 … 1 深夜 */
  night: number;
  /** 窗灯 */
  lamps: number;
  snow: number;
  fall: number;
}

interface SceneTextures {
  black: Texture;
  lampMap: Texture;
}

/** 灯塔光束每秒转过的弧度 */
const SWEEP = 0.42;

/** 一片植被在某一步里用的那份实例。share 是相对正面画面的比例 */
interface Crowd {
  geo: InstancedBufferGeometry;
  full: number;
  share: number;
  fat: { value: number };
}
/** 倒影被浪打碎、影子只有几厘米一格，都用不着画全 */
const MIRROR_SHARE = 0.45;
const SHADOW_SHARE = 0.55;

export class Slot {
  readonly scene = new Scene();
  readonly casters = new Scene();
  readonly shadowMap: WebGLRenderTarget;
  readonly u;
  private readonly grow = {
    one: u(1),
    maple: u(0),
    bridge: u(0),
    lantern: u(0),
  };
  private readonly obj = {
    dome: u(new Matrix4()),
    scope: u(new Matrix4()),
    boulder: u(new Matrix4()),
    whale: u(new Matrix4()),
    boat: u(new Matrix4()),
    sailboat: u(new Matrix4()),
    pebble: u(new Matrix4()),
  };
  private readonly grid = u(new Vector4());
  private readonly fadeGrass = { near: u([24, 40]), fat: u(1) };
  private readonly reveal = u(0);
  private readonly glassOut = u(1);
  private readonly glassIn = u(1);
  private readonly lightVP: { value: Matrix4 };
  private readonly outerClock = u(0);
  private readonly fall = u(0);
  private readonly rope = { behind: u(0), front: u(1) };
  private readonly blow = u(new Vector4(0, 0, 0, -1));
  private readonly spine = u(new Vector2());
  /** 巨鲸比身后的巨岛近，空气少隔着一些，剪影才压得住云 */
  private readonly whaleAir = u(0);
  private readonly parts: Record<string, Mesh> = {};
  private readonly crowds: Record<string, Crowd[]> = {};
  private readonly g: Uniforms;
  private readonly tex: SceneTextures;
  private readonly boulderAt: V3;
  private readonly assets: Assets;
  /** 草叶再减半，给跑不动的机器 */
  lean = false;
  /** 圆顶朝向与镜筒仰角，跟着目光转 */
  aim = { yaw: 0, pitch: 0.6 };

  constructor(
    global: Uniforms,
    a: Assets,
    tex: SceneTextures,
    boulderAt: V3,
    crown: V3,
    chimney: V3,
    glows: BufferGeometry,
    lanternGeo: InstancedBufferGeometry,
    snow: BufferGeometry,
    smoke: BufferGeometry,
    spout: BufferGeometry,
    gulls: BufferGeometry,
    shadowSize: number,
  ) {
    this.g = global;
    this.tex = tex;
    this.boulderAt = boulderAt;
    this.assets = a;
    // 只要深度。颜色附件省不掉，用最小的格式
    this.shadowMap = new WebGLRenderTarget(shadowSize, shadowSize, {
      format: RedFormat,
      depthTexture: new DepthTexture(shadowSize, shadowSize, FloatType),
    });
    this.shadowMap.texture.minFilter = this.shadowMap.texture.magFilter = NearestFilter;
    this.lightVP = u(new Matrix4());
    this.u = {
      uCam: u(new Vector3()),
      uK: u(1),
      uClock: u(0),
      uGiant: u(0),
      uFloatAt: u(new Vector3(...FLOAT)),
      uShadow: u(this.shadowMap.depthTexture as Texture),
      uShadowM: u(new Matrix4()),
      uLampMap: u(tex.black as Texture),
      uLightAt: u(new Vector3(...LIGHT_AT)),
      uBeam: u(new Vector4(0, 0, 1, 0)),
      uYou: u(new Vector4(0, 0, 0, 0)),
      uSnow: u(0),
      uLamps: u(new Vector3()),
      uLampAmt: u(new Vector4()),
      uGrown: u(new Vector2()),
      uBoulder: u(new Vector4(0, 0, 0, 0)),
    };
    this.scene.matrixWorldAutoUpdate = false;
    this.casters.matrixWorldAutoUpdate = false;
    this.build(a, crown, chimney, glows, lanternGeo, snow, smoke, spout, gulls);
  }

  private mat(s: Omit<MaterialSpec, 'uniforms'>, own: Uniforms = {}): RawShaderMaterial {
    return material({ ...s, uniforms: [this.g, this.u, own], defines: { ...COMMON_DEFINES, ...s.defines } });
  }

  private put(name: string, geo: BufferGeometry, m: RawShaderMaterial, passes: number[], order = 0): Mesh {
    const o = mesh(geo, m, passes, order);
    o.name = name;
    this.parts[name] = o;
    this.scene.add(o);
    return o;
  }

  private cast(
    name: string,
    geo: BufferGeometry,
    vert: string,
    defines: Record<string, string | number | boolean>,
    own: Uniforms,
    both = false,
  ): void {
    const o = mesh(
      geo,
      material({
        name: `shadow-${name}`,
        vert,
        frag: SHADOW_FRAG,
        uniforms: [this.g, this.u, own, { uLightVP: this.lightVP }],
        defines: { ...COMMON_DEFINES, ...defines },
        side: both ? 'both' : 'front',
      }),
      [0],
    );
    o.name = name;
    this.casters.add(o);
  }

  /** 有光照贴图坐标的构件。full 的几件要在布景齐全时烘 */
  bakeables(): { geo: BufferGeometry; obj?: { value: Matrix4 }; full: boolean }[] {
    const { assets: a, obj } = this;
    const bucket = (set: Assets['base'], full: boolean) =>
      [set.wood, set.solid, set.metal, set.rock].filter((g) => g.index?.count).map((geo) => ({ geo, full }));
    return [
      ...bucket(a.base, false),
      { geo: a.dome, obj: obj.dome, full: false },
      { geo: a.pines, full: false },
      { geo: a.boat, obj: obj.boat, full: false },
      ...bucket(a.bridge, true),
      { geo: a.maple, full: true },
    ];
  }

  /** 摆好烘焙用的布景。会动的、细碎的都收起来，树叶只留一部分 */
  stage(full: boolean): void {
    const k = full ? 1 : 0;
    this.aim = { yaw: 0, pitch: 0.6 };
    this.update(
      { cam: [0, 30, 60], k: 1, role: 0, clock: 0, outerClock: 0, giant: 0, reveal: 0, glassOut: 0, glassIn: 0 },
      { maple: k, bridge: k, boulder: 0, whale: 0, whaleTime: 0, lamp: 0, lanterns: 0, you: 0, pebble: 0 },
      { night: 0, lamps: 0, snow: 0, fall: 0 },
      { at: [0, 0, 0], amount: 0 },
    );
    for (const name of ['grass', 'harness', 'sailboat', 'fallen']) {
      const c = this.casters.getObjectByName(name);
      if (c) c.visible = false;
    }
    this.thin('leaves', 0.6);
    this.thin('needles', 0.6);
  }

  private build(
    a: Assets,
    crown: V3,
    chimney: V3,
    glows: BufferGeometry,
    lanternGeo: InstancedBufferGeometry,
    snow: BufferGeometry,
    smoke: BufferGeometry,
    spout: BufferGeometry,
    gulls: BufferGeometry,
  ): void {
    const both = [PASS.solid, PASS.mirror];
    const still: Uniforms = { uGrow: this.grow.one, uObj: u(new Matrix4()) };

    // 地形
    const ground = this.mat({ name: 'ground', vert: GROUND_VERT, frag: GROUND_FRAG });
    a.ground.forEach((geo, i) => this.put(`ground${i}`, geo, ground, both, 5));
    this.cast(
      'ground',
      a.ground[1],
      SHADOW_VERT.replace('in vec3 aux;', '').replace('deform(p, n, aux);', ''),
      {},
      still,
    );

    /** 一组分桶的构件 */
    const bucket = (
      name: string,
      set: Assets['base'],
      grow: { value: number },
      extra: Record<string, string | boolean>,
    ) => {
      const own: Uniforms = { ...still, uGrow: grow };
      const kinds: [keyof Assets['base'], Record<string, string | boolean>][] = [
        ['wood', { WOOD: true, LM: true }],
        ['solid', { LM: true }],
        ['metal', { METAL: true, LM: true }],
        ['rock', { ROCK: true, LM: true }],
      ];
      for (const [k, d] of kinds) {
        if (!set[k].index?.count) continue;
        this.put(
          `${name}.${k}`,
          set[k],
          this.mat({ name: `${name}.${k}`, vert: SOLID_VERT, frag: SOLID_FRAG, defines: { ...d, ...extra } }, own),
          both,
          1,
        );
        this.cast(`${name}.${k}`, set[k], SHADOW_VERT, extra, own, k !== 'rock');
      }
      if (set.glow.index?.count) {
        this.put(
          `${name}.glow`,
          set.glow,
          this.mat({ name: `${name}.glow`, vert: SOLID_VERT, frag: GLOW_FRAG, defines: extra }, own),
          both,
          1,
        );
      }
    };
    bucket('base', a.base, this.grow.one, {});
    bucket('bridge', a.bridge, this.grow.bridge, { RISE: true });

    const solid = (
      name: string,
      geo: BufferGeometry,
      defines: Record<string, string | boolean>,
      own: Uniforms,
      passes = both,
      side: 'front' | 'both' = 'front',
    ) => {
      const all = { ...still, ...own };
      const d = side === 'both' ? { ...defines, BOTH: true } : defines;
      this.put(name, geo, this.mat({ name, vert: SOLID_VERT, frag: SOLID_FRAG, defines: d, side }, all), passes, 1);
      this.cast(name, geo, SHADOW_VERT, defines, all, side === 'both');
    };
    // 绳网挡在玻璃前面的一半等玻璃画完再补，折射才不会取到它
    const net = { ROPE: true, NOSNOW: true, SPLIT: true };
    solid('harness', a.harness, net, { uPart: this.rope.behind });
    this.put(
      'net',
      a.harness,
      this.mat({ name: 'net', vert: SOLID_VERT, frag: SOLID_FRAG, defines: net }, { ...still, uPart: this.rope.front }),
      [PASS.clear],
      0,
    );
    solid('dome', a.dome, { OBJ: true, LM: true }, { uObj: this.obj.dome }, both, 'both');
    solid('scope', a.scope, { OBJ: true, SCOPE: true }, { uObj: this.obj.scope }, [PASS.solid]);
    solid('maple', a.maple, { SPROUT: true, BARK: true }, { uGrow: this.grow.maple });
    solid('pines', a.pines, { BARK: true }, {});
    solid('boulder', a.boulder, { ROCK: true, OBJ: true }, { uObj: this.obj.boulder });
    solid(
      'whale',
      a.whale,
      { WHALE: true, SWIM: true, OBJ: true, NOSNOW: true },
      { uObj: this.obj.whale, uSpine: this.spine, uGiant: this.whaleAir },
    );
    solid('boat', a.boat, { WOOD: true, OBJ: true, KEEP_DRY: true }, { uObj: this.obj.boat }, both, 'both');
    solid('sailboat', a.sailboat, { OBJ: true, NOSNOW: true }, { uObj: this.obj.sailboat }, both, 'both');
    this.put(
      'pebble',
      a.boulder,
      this.mat(
        { name: 'pebble', vert: SOLID_VERT, frag: SOLID_FRAG, defines: { ROCK: true, OBJ: true } },
        { ...still, uObj: this.obj.pebble },
      ),
      [PASS.solid],
      1,
    );

    // 植被与石头。每个槽位要有自己的实例数，所以几何外壳各一份、属性共用
    const shell = (g: InstancedBufferGeometry): InstancedBufferGeometry => {
      const c = new InstancedBufferGeometry();
      c.index = g.index;
      for (const [k, v] of Object.entries(g.attributes)) c.setAttribute(k, v);
      c.instanceCount = g.instanceCount;
      return c;
    };
    const plant = (
      name: string,
      geo: InstancedBufferGeometry,
      place: string,
      defines: Record<string, string | boolean>,
      own: Uniforms,
      mirrored = true,
    ) => {
      const d = { FLUTTER: '1.', ...defines };
      const shared: Uniforms = {
        uGrow: this.grow.one,
        uFade: this.fadeGrass.near,
        uCrown: u(new Vector3(...crown)),
        uSnowV: this.u.uSnow,
        ...own,
      };
      this.crowds[name] = [];
      const crowd = (share: number) => {
        const one: Crowd = { geo: shell(geo), full: geo.instanceCount, share, fat: u(1) };
        this.crowds[name].push(one);
        return { g: one.geo, all: { ...shared, uFat: one.fat } };
      };
      const draw = (id: string, share: number, pass: number) => {
        const { g, all } = crowd(share);
        this.put(
          id,
          g,
          this.mat({ name, vert: foliageVert(place), frag: FOLIAGE_FRAG, defines: d, side: 'both' }, all),
          [pass],
          2,
        );
      };
      draw(name, 1, PASS.solid);
      if (mirrored) draw(`${name}.mirror`, MIRROR_SHARE, PASS.mirror);
      const { g, all } = crowd(SHADOW_SHARE);
      this.cast(name, g, foliageShadow(place), d, all, true);
    };
    plant('leaves', a.leaves, LEAF_PLACE, { LEAF: true }, { uGrow: this.grow.maple });
    plant('fallen', a.fallen, LEAF_PLACE, { LEAF: true, FLUTTER: '0.' }, { uGrow: this.grow.maple }, false);
    plant('needles', a.needles, NEEDLE_PLACE, { NEEDLE: true }, {});
    plant('grass', a.grass, GRASS_PLACE, { GRASS: true }, {}, false);
    a.stones.forEach((geo, i) => {
      const g = shell(geo);
      this.put(`stones${i}`, g, this.mat({ name: 'stones', vert: STONE_VERT, frag: STONE_FRAG }), [PASS.solid], 3);
      this.cast(`stones${i}`, shell(a.stoneCasters[i]), STONE_SHADOW, {}, {});
    });
    this.put('gulls', gulls, this.mat({ name: 'gulls', vert: GULL_VERT, frag: GULL_FRAG, side: 'both' }), both, 2);

    // 灯笼
    const lantern = shell(lanternGeo);
    this.put(
      'lanterns',
      lantern,
      this.mat(
        { name: 'lanterns', vert: LANTERN_VERT, frag: SOLID_FRAG, defines: { LANTERN: true } },
        { ...still, uGrow: this.grow.lantern },
      ),
      both,
      2,
    );

    // 海与水帘
    this.put(
      'water',
      a.sea,
      this.mat({ name: 'water', vert: WATER_VERT, frag: WATER_FRAG, side: 'both' }, { uGrid: this.grid }),
      [PASS.water],
      0,
    );
    this.put(
      'hull',
      a.hull,
      this.mat(
        { name: 'hull', vert: HULL_VERT, frag: HULL_FRAG, defines: { HULL_R: f(DOME_R) } },
        { uOuterClock: this.outerClock },
      ),
      [PASS.solid],
      6,
    );
    this.put(
      'curtain',
      a.curtain,
      this.mat(
        {
          name: 'curtain',
          vert: HULL_VERT,
          frag: HULL_FRAG,
          side: 'back',
          defines: { HULL_R: f(GLASS_R), FROM_INSIDE: true },
        },
        { uOuterClock: this.outerClock },
      ),
      both,
      6,
    );

    // 玻璃：外面看 / 里面看
    this.put(
      'float',
      a.shell,
      this.mat(
        { name: 'float', vert: GLASS_VERT, frag: FLOAT_FRAG, defines: { SHELL_R: f(GLASS_R) } },
        { uReveal: this.reveal, uFade: this.glassOut },
      ),
      [PASS.clear],
      2,
    );
    this.put(
      'shell',
      a.shell,
      this.mat(
        {
          name: 'shell',
          vert: GLASS_VERT,
          frag: DOME_FRAG,
          side: 'back',
          blend: 'over',
          defines: { SHELL_R: f(DOME_R) },
        },
        { uFade: this.glassIn },
      ),
      [PASS.clear],
      1,
    );

    // 光晕、雪、烟
    this.put(
      'halos',
      glows,
      this.mat({ name: 'halos', vert: GLOW_VERT, frag: GLOW_SPRITE_FRAG, blend: 'over', depthTest: false }),
      [PASS.clear],
      5,
    );
    this.put(
      'snow',
      snow,
      this.mat({ name: 'snow', vert: SNOW_VERT, frag: SNOW_FRAG, blend: 'over' }, { uFall: this.fall, uBox: u(26) }),
      [PASS.clear],
      6,
    );
    const puff = { frag: SMOKE_FRAG, blend: 'over' as const };
    this.put(
      'smoke',
      smoke,
      this.mat(
        { name: 'smoke', vert: SMOKE_VERT, ...puff, defines: { PUFF_TINT: 'vec3(.62, .64, .66)' } },
        { uFrom: u(new Vector3(...chimney)), uGrow: this.grow.bridge },
      ),
      [PASS.clear],
      4,
    );
    this.put(
      'spout',
      spout,
      this.mat(
        { name: 'spout', vert: SPOUT_VERT, ...puff, defines: { PUFF_TINT: 'vec3(.92, .95, .97)' } },
        { uBlow: this.blow },
      ),
      [PASS.clear],
      4,
    );
  }

  private show(name: string, on: boolean): void {
    this.parts[name].visible = on;
    const c = this.casters.getObjectByName(name);
    if (c) c.visible = on;
  }

  /** 只画前 frac 份实例，剩下的把个头放大一点补上 */
  private thin(name: string, frac: number): void {
    for (const { geo, full, share, fat } of this.crowds[name]) {
      const k = frac * share * (this.lean ? 0.4 : 1);
      geo.instanceCount = Math.max(1, Math.round(full * k));
      fat.value = Math.min(2.4, 1 / Math.sqrt(k));
    }
  }

  update(p: Place, ft: Features, weather: Weather, you: { at: V3; amount: number }): void {
    const { night, lamps } = weather;
    const { u: s, grow } = this;
    s.uCam.value.set(...p.cam);
    s.uK.value = p.k;
    s.uClock.value = p.clock;
    s.uGiant.value = p.giant;
    this.whaleAir.value = p.giant * 0.55;
    s.uSnow.value = weather.snow;
    this.fall.value = p.role === 0 ? weather.fall : 0;
    this.outerClock.value = p.outerClock;
    grow.maple.value = ft.maple;
    grow.bridge.value = ft.bridge;
    grow.lantern.value = ft.lanterns;
    this.reveal.value = p.reveal;
    this.glassOut.value = p.glassOut;
    this.glassIn.value = p.glassIn;

    // 光
    const a = p.clock * SWEEP;
    s.uBeam.value.set(Math.sin(a) * 0.9994, -0.035, Math.cos(a) * 0.9994, ft.lamp);
    s.uYou.value.set(...you.at, you.amount * ft.you);
    s.uLampMap.value = ft.lanterns > 0.001 ? this.tex.lampMap : this.tex.black;
    s.uLamps.value.set(lamps, Math.max(ft.lamp, 0), lamps * ft.bridge);
    s.uLampAmt.value.set(
      ft.lanterns * Math.max(night, 0.12),
      ft.lamp * (0.35 + 0.65 * night),
      lamps * ft.bridge,
      lamps,
    );

    // 会动的物体
    const t = p.clock;
    this.obj.dome.value.makeRotationY(this.aim.yaw).setPosition(...DOME_AT);
    const m = this.obj.scope.value.makeRotationY(this.aim.yaw);
    m.multiply(new Matrix4().makeRotationX(this.aim.pitch)).setPosition(...SCOPE_AT);
    const lift = 1 - ft.boulder;
    const [bx, by, bz] = this.boulderAt;
    this.obj.boulder.value
      .makeRotationY(0.6 * lift)
      .setPosition(
        bx + 3 * lift * lift,
        by + 0.25 * Math.sin(Math.min(lift * 14, 1.57)) + 95 * lift * lift * lift,
        bz + 10 * lift * lift,
      );
    s.uGrown.value.set(ft.maple, ft.bridge);
    s.uBoulder.value.set(bx, by - 0.3, bz, Math.max(0, 1 - lift * 5));
    this.whale(ft.whaleTime, ft.whale);
    this.obj.boat.value
      .makeRotationY(0.24 + 0.04 * Math.sin(t * 0.4))
      .multiply(new Matrix4().makeRotationZ(0.03 * Math.sin(t * 1.1)))
      .multiply(new Matrix4().makeRotationX(0.02 * Math.sin(t * 0.83 + 1)))
      .setPosition(8.5 + 0.06 * Math.sin(t * 0.31), 0.06 + 0.035 * Math.sin(t * 1.02), 44.6);
    const sail = 0.9 + t * 0.0105;
    const R = 69.5;
    this.obj.sailboat.value
      .makeRotationY(sail + Math.PI / 2)
      .multiply(new Matrix4().makeRotationZ(-0.09 + 0.02 * Math.sin(t * 0.7)))
      .setPosition(Math.sin(sail) * R, 0.05 + 0.05 * Math.sin(t * 0.9), Math.cos(sail) * R);

    this.pebble(ft.pebble);
    this.detail(p, ft);
    this.gridFor(p.cam);
  }

  /** 摆好鲸和它喷出的水汽。on 从 0 到 1 时从深处升上来 */
  private whale(t: number, on: number): void {
    const { at, yaw, pitch, bend, arch } = whaleAt(t);
    const sunk = 7 * (1 - on) * (1 - on);
    this.obj.whale.value
      .makeRotationY(yaw)
      .multiply(new Matrix4().makeRotationX(pitch))
      .setPosition(at[0], at[1] - sunk, at[2]);
    this.spine.value.set(bend, arch);
    // 水汽留在喷出时的地方，鲸自己往前游走
    const age = sinceBlow(t);
    const seen = on > 0.9 && age < 6;
    this.blow.value.set(...(seen ? onWhale(whaleAt(t - age), BLOWHOLE) : BLOWHOLE), seen ? age : -1);
  }

  private pebble(on: number): void {
    // 巨石缩小 320 倍，就是码头板上一颗一厘米的石子
    const k = S * (on > 0 ? 1 : 0);
    this.obj.pebble.value.makeScale(k, k, k).setPosition(PEBBLE[0], PEBBLE[1] + 0.4 * (1 - on) * (1 - on), PEBBLE[2]);
  }

  private detail(p: Place, ft: Features): void {
    const { cam, role } = p;
    const span = Math.hypot(...cam);
    const here = role === 0;
    const inner = role === 1;
    const giant = role === -1;
    const visible = !inner || p.reveal > 0.001;
    this.scene.visible = visible;
    if (!visible) {
      return;
    }
    const lod = here ? 0 : inner ? (span < 150 ? 0 : 1) : 2;
    const mirrorLod = Math.min(2, lod + 1);
    for (let i = 0; i < 3; i++) {
      const o = this.parts[`ground${i}`];
      o.layers.disableAll();
      if (i === lod) o.layers.enable(PASS.solid);
      if (i === mirrorLod) o.layers.enable(PASS.mirror);
      o.visible = i === lod || i === mirrorLod;
    }
    const near = Math.hypot(cam[0] - FLOAT[0], cam[1], cam[2] - FLOAT[2]);
    const roped = here && near < 26;
    this.show('harness', giant || roped);
    this.show('net', roped);
    this.rope.behind.value = roped ? -1 : 0;
    this.show('pebble', here && ft.pebble > 0.001 && near < 12);
    this.show('scope', !giant);
    this.show('boulder', ft.boulder > 0.002);
    this.show('whale', ft.whale > 0.01);
    for (const k of ['wood', 'solid', 'metal', 'rock', 'glow'])
      if (this.parts[`bridge.${k}`]) this.show(`bridge.${k}`, ft.bridge > 0.001);
    const tree = ft.maple > 0.001;
    this.show('maple', tree);
    this.show('leaves', tree);
    this.show('leaves.mirror', tree);
    this.show('fallen', tree && !giant);
    this.show('grass', !giant);
    this.show('gulls', !giant);
    this.show('boat', true);
    // 隔着一层玻璃看，小石头不到一个像素
    const reach = [Infinity, 130, 60];
    this.assets.stones.forEach((_, i) =>
      this.show(`stones${i}`, !giant && (here || span < reach[Math.floor(i / STONE_SHAPES)])),
    );
    this.show('lanterns', ft.lanterns > 0.001);

    const far = Math.max(0, Math.min(1, inner ? (span - 100) / 190 : (span - 40) / 60));
    this.thin('leaves', giant ? 0.16 : 1 - 0.62 * far);
    this.thin('needles', giant ? 0.3 : 1 - 0.55 * far);
    this.thin('grass', inner ? 0.35 : 1);
    this.fadeGrass.near.value = inner ? [900, 1000] : [30, 52];

    this.show('water', true);
    this.show('hull', inner);
    this.show('curtain', here);
    this.show('float', inner);
    this.show('shell', here);
    this.show('halos', true);
    this.show('snow', here && this.fall.value > 0.01);
    this.show('smoke', !giant && ft.bridge > 0.95);
    this.show('spout', this.blow.value.w >= 0);
  }

  /** 海面网格的中心跟着镜头，镜头在罩外时停在最近的圆边 */
  private gridFor(cam: V3): void {
    const r = Math.hypot(cam[0], cam[2]);
    const cap = DOME_R - 1.5;
    const k = r > cap ? cap / r : 1;
    const h = Math.abs(cam[1]);
    const out = Math.max(0, r - cap);
    const r0 = Math.max(0.012, 0.03 * Math.hypot(h, out));
    this.grid.value.set(cam[0] * k, cam[2] * k, r0, Math.log(1 + 165 / r0));
  }

  /** 主光方向变化后重画阴影 */
  aimShadow(dir: V3, reversed: boolean): void {
    const at: V3 = [-9, 3, -1];
    const z = new Vector3(...dir).normalize();
    const x = new Vector3(0, 1, 0).cross(z).normalize();
    const y = z.clone().cross(x);
    const h = SHADOW_SPAN / 2;
    const c = new Vector3(...at);
    // 光空间：xy 归一到 -1..1，t 从光源一侧 0 到远处 1
    const row = (v: Vector3, k: number, o: number) => [v.x * k, v.y * k, v.z * k, o - v.dot(c) * k];
    const X = row(x, 1 / h, 0);
    const Y = row(y, 1 / h, 0);
    const T = row(z, -1 / SHADOW_DEPTH, 0.5);
    const Z = reversed ? T.map((v, i) => (i === 3 ? 1 - v : -v)) : T.map((v, i) => (i === 3 ? v * 2 - 1 : v * 2));
    const set = (m: Matrix4, a: number[], b: number[], d: number[]) =>
      m.set(a[0], a[1], a[2], a[3], b[0], b[1], b[2], b[3], d[0], d[1], d[2], d[3], 0, 0, 0, 1);
    set(this.lightVP.value, X, Y, Z);
    const half = (r: number[]) => r.map((v, i) => (i === 3 ? v * 0.5 + 0.5 : v * 0.5));
    set(this.u.uShadowM.value, half(X), half(Y), T);
  }
}

/** 小石子放在码头尽头的木板上 */
const PEBBLE: V3 = [5.6, 1.06, 48.2];

const LANTERN_VERT = SOLID_VERT.replace(
  'in vec3 aux;',
  /* glsl */ `in vec3 aux;
in vec4 instA;
in vec4 instB;`,
).replace(
  'deform(p, n, aux);',
  /* glsl */ `float k = smoothstep(instB.x * .8, instB.x * .8 + .2, uGrow);
  float c = cos(instA.w), s = sin(instA.w);
  p *= instB.y * k;
  p.xz = mat2(c, -s, s, c) * p.xz;
  n.xz = mat2(c, -s, s, c) * n.xz;
  p += instA.xyz;`,
);
