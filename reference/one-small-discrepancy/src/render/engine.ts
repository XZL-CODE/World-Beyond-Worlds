/**
 * 渲染流程。每帧：
 *   海浪贴图、云图的一条、一张阴影 → 倒影 → 不透明物 → 海面（折射前一步的画面）→ 玻璃与光效 → 后期
 * 主画面只用一个 4x 多重采样目标。每一步结束后，颜色和深度各解析一份进贴图，多重采样缓冲原样留着，
 * 下一步接着往上画：水和玻璃从贴图里读到身后的画面，边缘仍然是逐采样点的抗锯齿。
 */
import {
  PerspectiveCamera,
  DepthTexture,
  FloatType,
  HalfFloatType,
  LessEqualDepth,
  LinearFilter,
  Matrix3,
  Matrix4,
  Mesh,
  Scene,
  Vector2,
  Vector3,
  Vector4,
  WebGLRenderer,
  WebGLRenderTarget,
  type RawShaderMaterial,
  type Texture,
} from 'three';
import type { WorldData } from '../world/worker.ts';
import { SURFACE } from '../world/island/whale.ts';
import { S, inward, outward, type V3 } from '../world/scale.ts';
import { makeAssets, type Assets } from './assets.ts';
import { bakeSky } from './bake.ts';
import { BACK_FRAG, BACK_VERT, BEAM_FRAG, gullGeometry, puffGeometry, snowGeometry } from './fx.ts';
import { Blit, PASS, material, screenTriangle, u, worldMatrix, type Uniforms } from './gpu.ts';
import { LampLight } from './lamps.ts';
import { sunDir, type Look } from './look.ts';
import { OceanTile } from './ocean.ts';
import { Post } from './post.ts';
import { SkyPano } from './sky.ts';
import { FIELD_SPAN, Slot, type Features, type Place } from './slot.ts';
import { cloudVolume, noiseTexture, rockTexture, woodTexture } from './textures.ts';

export interface View {
  /** 镜头在当前层世界里的位置 */
  cam: V3;
  right: V3;
  up: V3;
  fwd: V3;
  /** 竖直视角，弧度 */
  fov: number;
  /** 画面整体往右、往上平移多少（画面半宽、半高为 1）。界面盖住一边时让主体移到露出来的那边，透视不变 */
  shift: [number, number];
}

export interface Frame {
  /** 当前层编号 */
  level: number;
  view: View;
  look: Look;
  /** 对焦距离（当前层的米）与光圈，光圈 = 无穷远处弥散半径占画面高度的比例 */
  focus: number;
  aperture: number;
  /** 外、中、内三层各自的时钟 */
  clocks: [number, number, number];
  /** 任意一层的内容 */
  features: (level: number) => Features;
  you: { at: V3; amount: number };
  aim: { yaw: number; pitch: number };
  /** 外层的淡化 */
  giant: number;
  glassOut: number;
  glassIn: number;
  develop: number;
  pass: number;
  /** 离镜头最近的玻璃有多远（当前层的米），只在没有反向深度时用来定近裁面 */
  clearance: number;
  /** 云的时间 */
  drift: number;
  /** 机器跑不动，少画些草叶 */
  lean?: boolean;
}

interface EngineOptions {
  shadowSize?: number;
  samples?: number;
  /** 每帧同步算完整张云图和三张阴影，截图用 */
  exact?: boolean;
  /** 天空光遮蔽取多少个方向，0 = 不烘 */
  bake?: number;
  /** 云图宽度 */
  sky?: number;
  onProgress?: (k: number) => void;
}

export class Engine {
  readonly renderer: WebGLRenderer;
  readonly lamps: LampLight;
  private readonly g: Uniforms;
  private readonly blit: Blit;
  private readonly slots: Slot[] = [];
  private readonly ocean: OceanTile;
  private readonly sky: SkyPano;
  private readonly post: Post;
  private readonly camera = new PerspectiveCamera();
  private readonly backScene = new Scene();
  private readonly beamScene = new Scene();
  private main!: WebGLRenderTarget;
  private mirror!: WebGLRenderTarget;
  private readonly reversed: boolean;
  private readonly samples: number;
  private frame = 0;
  private turn = 0;
  private skyReady = false;
  readonly exact: boolean;
  private readonly size = new Vector2();

  static async create(canvas: HTMLCanvasElement, world: WorldData, o: EngineOptions = {}): Promise<Engine> {
    const renderer = new WebGLRenderer({
      canvas,
      antialias: false,
      alpha: false,
      depth: false,
      stencil: false,
      powerPreference: 'high-performance',
      reversedDepthBuffer: true,
    });
    const assets = makeAssets(world);
    const engine = new Engine(renderer, world, assets, o);
    const count = o.bake ?? 96;
    if (count > 0) {
      const shared = {
        height: assets.height,
        trail: assets.groundMap,
        reversed: engine.reversed,
        fieldSpan: FIELD_SPAN,
      };
      const { atlas, ground } = await bakeSky(
        renderer,
        engine.blit,
        engine.slots[0],
        shared,
        count,
        o.onProgress ?? (() => undefined),
      );
      engine.g.uAoTex.value = atlas;
      engine.g.uGroundMap.value = ground;
    }
    return engine;
  }

  private constructor(renderer: WebGLRenderer, world: WorldData, assets: Assets, o: EngineOptions) {
    this.renderer = renderer;
    this.exact = o.exact ?? false;
    renderer.autoClear = false;
    renderer.setPixelRatio(1);
    this.reversed = renderer.capabilities.reversedDepthBuffer === true;
    this.samples = o.samples ?? 4;
    this.blit = new Blit(renderer);
    const noise = noiseTexture();
    this.ocean = new OceanTile(Math.min(8, renderer.capabilities.getMaxAnisotropy()));
    const shadowSize = o.shadowSize ?? 3072;
    const v3 = () => u(new Vector3());
    const v4 = () => u(new Vector4());
    this.g = {
      uRes: u(new Vector2()),
      uNear: u(0.02),
      uRev: u(this.reversed ? 1 : 0),
      uPx: u(0.001),
      uFrame: u(0),
      uMirror: u(0),
      uLens: v4(),
      uNoise: u(noise as Texture),
      uSunDir: v3(),
      uSunCol: v3(),
      uZenith: v3(),
      uMid: v3(),
      uHorizon: v3(),
      uGlow: v3(),
      uHaze: v4(),
      uSkyA: u(null),
      uSkyB: u(null),
      uSkyMix: u(1),
      uShadowP: u(new Vector4(1 / shadowSize, 1, 0.055, 1)),
      uAmbUp: v3(),
      uAmbSide: v3(),
      uAmbDown: v3(),
      uBeamCol: u(new Vector3(1, 0.82, 0.55)),
      uYouCol: u(new Vector3(1.0, 0.72, 0.42)),
      uWet: u(0),
      uRock: u(null),
      uWood: u(null),
      uAoTex: u(assets.ao),
      uGroundMap: u(assets.groundMap),
      uHeight: u(assets.height),
      uOcean: u(this.ocean.texture),
      uCaustics: u(this.ocean.caustics),
      uScene: u(null),
      uDepth: u(null),
      uMirrorTex: u(null),
      uVP: u(new Matrix4()),
      uView: u(new Matrix3()),
      uRays: u(new Matrix3()),
      uWind: u(0.3),
      uSea: v4(),
      uSeaDeep: v3(),
      uSeaClear: v3(),
    };
    this.g.uRock.value = rockTexture(renderer, this.blit, this.exact ? 1024 : 2048);
    this.g.uWood.value = woodTexture(renderer, this.blit);

    this.lamps = new LampLight();
    const tex = { black: this.lamps.black, lampMap: this.lamps.map };
    const snow = snowGeometry(5200);
    const smoke = puffGeometry(26);
    const spout = puffGeometry(34);
    const gulls = gullGeometry().geometry;
    const { island } = world;
    const chimney = this.lamps.chimney;
    for (let i = 0; i < 3; i++) {
      this.slots.push(
        new Slot(
          this.g,
          assets,
          tex,
          island.boulderAt,
          island.crown,
          chimney,
          this.lamps.halos,
          this.lamps.geometry,
          snow,
          smoke,
          spout,
          gulls,
          shadowSize,
        ),
      );
    }

    this.sky = new SkyPano(
      this.g,
      {
        uVolume: u(cloudVolume()),
        uCloud: v4(),
        uCloudSun: v3(),
        uCloudAmb: v3(),
        uCloudDir: v3(),
        uCirrus: u(0),
      },
      o.sky ?? 3072,
    );

    const tri = screenTriangle();
    const full = (m: RawShaderMaterial, scene: Scene, order: number) => {
      const o = new Mesh(tri, m);
      o.frustumCulled = false;
      o.renderOrder = order;
      o.layers.enableAll();
      scene.matrixWorldAutoUpdate = false;
      scene.add(o);
    };
    const back = material({
      name: 'back',
      vert: BACK_VERT,
      frag: BACK_FRAG,
      uniforms: [this.g, { uCam: v3(), uK: u(1), uGiant: u(0), uStars: u(0), uMoon: v4() }],
      depthWrite: false,
    });
    back.depthFunc = LessEqualDepth;
    this.back = back;
    full(back, this.backScene, 0);
    this.beam = material({
      name: 'beam',
      vert: BACK_VERT,
      frag: BEAM_FRAG,
      uniforms: [
        this.g,
        {
          uLampRel: u([0, 1, 2].map(() => new Vector3())),
          uLampBeam: u([0, 1, 2].map(() => new Vector4())),
          uLampK: u([1, 1, 1]),
          uBeamTint: u(new Vector3(1, 0.8, 0.52)),
          uAir: u(0),
        },
      ],
      blend: 'over',
      depthTest: false,
    });
    full(this.beam, this.beamScene, 0);
    this.post = new Post(renderer, this.blit, noise);
  }

  private readonly back: RawShaderMaterial;
  private readonly beam: RawShaderMaterial;

  /** 传入 CSS 尺寸和像素比 */
  resize(w: number, h: number, dpr: number): void {
    const x = Math.max(16, Math.round(w * dpr));
    const y = Math.max(16, Math.round(h * dpr));
    this.renderer.setSize(x, y, false);
    this.main?.dispose();
    this.main?.depthTexture?.dispose();
    this.mirror?.dispose();
    this.main = new WebGLRenderTarget(x, y, {
      type: HalfFloatType,
      samples: this.samples,
      minFilter: LinearFilter,
      magFilter: LinearFilter,
      depthTexture: new DepthTexture(x, y, FloatType),
    });
    this.mirror = new WebGLRenderTarget(Math.max(8, x >> 1), Math.max(8, y >> 1), {
      type: HalfFloatType,
      minFilter: LinearFilter,
      magFilter: LinearFilter,
    });
    this.post.resize(x, y);
    this.g.uScene.value = this.main.texture;
    this.g.uDepth.value = this.main.depthTexture;
    this.g.uMirrorTex.value = this.mirror.texture;
    this.size.set(x, y);
  }

  /** 与某一层对应的槽位；换层时只有新进来的那一层需要重新布置 */
  private slotFor(level: number): Slot {
    return this.slots[((level % 3) + 3) % 3];
  }

  private applyLook(l: Look, drift: number): void {
    const { g } = this;
    const dir = sunDir(l.sun);
    g.uSunDir.value.set(...dir);
    const set = (k: string, v: number[]) => g[k].value.set(...v);
    set('uSunCol', l.sunCol);
    set('uZenith', l.zenith);
    set('uMid', l.mid);
    set('uHorizon', l.horizon);
    set('uGlow', l.glow);
    set('uHaze', l.haze);
    set('uAmbUp', l.ambUp);
    set('uAmbSide', l.ambSide);
    set('uAmbDown', l.ambDown);
    set('uSea', l.sea);
    set('uSeaDeep', l.seaDeep);
    set('uSeaClear', l.seaClear);
    g.uWind.value = l.wind;
    g.uWet.value = l.wet;
    const s = this.sky.own;
    s.uCloud.value.set(l.cloud[0], l.cloud[1], l.cloud[2], drift);
    s.uCloudSun.value.set(...l.cloudSun);
    s.uCloudAmb.value.set(...l.cloudAmb);
    s.uCloudDir.value.set(...dir);
    s.uCirrus.value = l.cirrus;
    const b = this.back.uniforms;
    b.uStars.value = l.stars;
    b.uMoon.value.set(...dir, l.moon);
    this.beam.uniforms.uAir.value = l.air;
  }

  /** 设置投影与视线。mirror 时整个世界按海面翻转 */
  private aim(v: View, near: number, mirror: boolean): void {
    const { g } = this;
    const aspect = this.size.x / this.size.y;
    const fy = 1 / Math.tan(v.fov / 2);
    const fx = fy / aspect;
    const { right: r, up, fwd } = v;
    const [sx, sy] = v.shift;
    const s = mirror ? -1 : 1;
    // 无穷远投影；反向深度时 z_clip = near
    const zr = this.reversed ? [0, 0, 0, near] : [fwd[0], fwd[1] * s, fwd[2], -2 * near];
    g.uVP.value.set(
      r[0] * fx + fwd[0] * sx,
      (r[1] * fx + fwd[1] * sx) * s,
      r[2] * fx + fwd[2] * sx,
      0,
      up[0] * fy + fwd[0] * sy,
      (up[1] * fy + fwd[1] * sy) * s,
      up[2] * fy + fwd[2] * sy,
      0,
      zr[0],
      zr[1],
      zr[2],
      zr[3],
      fwd[0],
      fwd[1] * s,
      fwd[2],
      0,
    );
    const [mx, my, mz] = [0, 1, 2].map((i) => fwd[i] - (r[i] / fx) * sx - (up[i] / fy) * sy);
    g.uRays.value.set(r[0] / fx, up[0] / fy, mx, (r[1] / fx) * s, (up[1] / fy) * s, my * s, r[2] / fx, up[2] / fy, mz);
    g.uView.value.set(r[0], r[1], r[2], up[0], up[1], up[2], -fwd[0], -fwd[1], -fwd[2]);
    g.uNear.value = near;
    g.uMirror.value = mirror ? 1 : 0;
    worldMatrix.identity();
    if (mirror) worldMatrix.makeScale(1, -1, 1);
  }

  private draw(scene: Scene, pass: number, target: WebGLRenderTarget): void {
    this.camera.layers.set(pass);
    this.renderer.setRenderTarget(target);
    this.renderer.render(scene, this.camera);
  }

  private shadow(slot: Slot, look: Look): void {
    slot.aimShadow(sunDir(look.sun), this.reversed);
    this.renderer.setRenderTarget(slot.shadowMap);
    this.renderer.clear(false, true, false);
    this.camera.layers.set(0);
    this.renderer.render(slot.casters, this.camera);
  }

  render(f: Frame): void {
    const { g, renderer } = this;
    this.frame++;
    g.uFrame.value = this.exact ? 1 : this.frame;
    g.uRes.value.copy(this.size);
    const { look, view } = f;
    this.applyLook(look, f.drift);
    this.ocean.update(renderer, this.blit, f.clocks[1]);
    if (this.exact || !this.skyReady) this.sky.fill(this.blit);
    else this.sky.step(this.blit);
    this.skyReady = true;

    // 反向深度在近处远处都够精细，近裁面可以一直贴着镜头；没有它时只能跟着最近的玻璃伸缩
    const near = this.reversed ? 0.004 : Math.min(0.15, Math.max(0.004, f.clearance * 0.3));
    const px = (2 * Math.tan(view.fov / 2)) / this.size.y;
    g.uPx.value = px;
    const maxPx = this.post.maxBlur;
    g.uLens.value.set(f.focus, (f.aperture * this.size.y) / 2, maxPx, 0);

    const night = 1 - Math.min(1, (look.ambUp[0] + look.ambUp[1] + look.ambUp[2] + look.sunCol[0]) / 2.2);
    const weather = { night, lamps: look.lamps, snow: look.snow, fall: look.fall };
    const cams: V3[] = [outward(view.cam), view.cam, inward(view.cam)];
    const place = (i: number): Place => ({
      cam: cams[i],
      k: [1 / S, 1, S][i],
      role: (i - 1) as -1 | 0 | 1,
      clock: f.clocks[i],
      outerClock: f.clocks[Math.max(0, i - 1)],
      giant: i === 0 ? f.giant : 0,
      reveal: this.reveal(cams[1]),
      glassOut: f.glassOut,
      glassIn: f.glassIn,
    });
    const active = [0, 1, 2].map((i) => this.slotFor(f.level + i - 1));
    active.forEach((s, i) => {
      s.aim = f.aim;
      s.lean = f.lean ?? false;
      s.update(place(i), f.features(f.level + i - 1), weather, f.you);
    });
    // 外层在淡出到看不见时直接不画
    active[0].scene.visible = f.giant < 60;

    // 阴影轮流更新
    const list = this.exact ? active : [active[[1, 2, 1, 0][this.turn++ % 4]]];
    for (const s of list) if (s.scene.visible) this.shadow(s, look);

    const beam = this.beam.uniforms;
    active.forEach((s, i) => {
      const k = [1 / S, 1, S][i];
      const l = s.u.uLightAt.value;
      beam.uLampRel.value[i].set((l.x - cams[i][0]) * k, (l.y - cams[i][1]) * k, (l.z - cams[i][2]) * k);
      beam.uLampBeam.value[i].copy(s.u.uBeam.value);
      if (!s.scene.visible) beam.uLampBeam.value[i].w = 0;
      if (i === 0) beam.uLampBeam.value[i].w *= Math.exp(-f.giant * 0.35);
      beam.uLampK.value[i] = k;
    });

    // 1. 倒影
    this.aim(view, near, true);
    for (const s of active) s.u.uCam.value.y *= -1;
    g.uRes.value.set(this.mirror.width, this.mirror.height);
    renderer.setRenderTarget(this.mirror);
    renderer.clear(true, true, false);
    for (const s of [active[1], active[2], active[0]]) this.draw(s.scene, PASS.mirror, this.mirror);
    this.draw(this.backScene, PASS.mirror, this.mirror);
    for (const s of active) s.u.uCam.value.y *= -1;
    g.uRes.value.copy(this.size);

    // 2. 不透明
    this.aim(view, near, false);
    renderer.setRenderTarget(this.main);
    renderer.clear(true, true, false);
    // 三个场景画进同一个目标，只在最后一次解析
    this.group([active[2].scene, active[1].scene, active[0].scene, this.backScene], PASS.solid);
    // 3. 海面
    this.group([active[1].scene, active[2].scene, active[0].scene], PASS.water);
    // 4. 玻璃与光
    this.group([active[0].scene, active[1].scene, active[2].scene, this.beamScene], PASS.clear);

    this.post.run(this.main, look, { frame: this.exact ? 1 : this.frame, develop: f.develop, pass: f.pass });
  }

  /** 把几个场景合成一次 render 调用，省掉中间的多重采样解析 */
  private readonly root = new Scene();
  private group(scenes: Scene[], pass: number): void {
    const { root } = this;
    root.matrixWorldAutoUpdate = false;
    root.children = scenes;
    scenes.forEach((s, i) => {
      for (const o of s.children) o.renderOrder = (o.renderOrder % 100) + i * 100;
    });
    this.draw(root, pass, this.main);
    root.children = [];
  }

  /** 球里的世界在屏幕上多大时才值得真的画 */
  private reveal(cam: V3): number {
    const p = inward(cam);
    const d = Math.hypot(...p) * S;
    return Math.max(0, Math.min(1, (46 - d) / 16));
  }

  /** 预先编译全部着色器。三个槽位的源码相同，编译一份即可 */
  async warm(): Promise<void> {
    const { renderer, camera } = this;
    const slot = this.slots[0];
    const list = [slot.scene, slot.casters, this.backScene, this.beamScene];
    await Promise.all(list.map((s) => renderer.compileAsync(s, camera)));
  }

  /**
   * 彩排：把所有东西都摆出来画一帧，画面仍是白纸。
   * 有的驱动要到第一次绘制才真正生成管线，先付掉这笔开销，途中新东西出场时就不会卡。
   */
  rehearse(f: Frame): void {
    const all = {
      maple: 1,
      boulder: 1,
      bridge: 1,
      whale: 1,
      whaleTime: SURFACE.south,
      lamp: 1,
      lanterns: 1,
      you: 1,
      pebble: 1,
    };
    const look = { ...f.look, stars: 1, moon: 1, lamps: 1, air: 1, snow: 1, fall: 1, cirrus: 1 };
    this.render({ ...f, look, features: () => all, giant: 1, glassOut: 1, glassIn: 1, develop: 0 });
    this.skyReady = false;
  }
}
