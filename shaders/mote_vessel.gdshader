// The inside of the thing a mote world lies in, a hundred paces off and as high as a mountain. Made by worlds/mote/vessel.gd.
// UV: x round the wall 0..1, y metres above the ground. COLOR.r: 1 where the wall faces down on the land (shoulder, ceiling).
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled, fog_disabled;
#include "lib/air.gdshaderinc"

uniform int u_kind = 0;        // 0 bottle, 1 shell, 2 teacup, 3 music box, 4 hand drum, 5 snow shaker, 6 ink box
uniform float u_top = 100.0;   // height of the wall
uniform float u_wide = 850.0;  // metres round it
uniform float u_clear = 0.0;   // 1: glass
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

float grain(vec2 p) { return texture(g_noise, p).r; }
float band(float x, float at, float w) { return smoothstep(w, w * 0.4, abs(x - at)); }
mat2 turn(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

// what stands outside the glass: a room, too large to be sharp. d: the way one looks
vec3 room(vec3 d) {
	float a = atan(d.x, -d.z);
	vec3 c = sky_base(d, 0.3);
	vec4 cl = clouds_soft(vec3(d.x, abs(d.y) + 0.02, d.z), 0.02);
	c = cl.rgb + cl.a * c;
	// a window frame and, turned away from it, the dark of the room
	vec2 w = vec2(a - 0.55, d.y - 0.44);
	float frame = max(band(w.x, 0.0, 0.055), band(w.y, 0.02, 0.040));
	frame = max(frame, smoothstep(0.44, 0.53, max(abs(w.x), abs(w.y) * 1.45)));
	float back = smoothstep(0.2, 1.5, abs(a - 0.55));
	vec3 dark = mix(vec3(luma(c)) * vec3(0.62, 0.50, 0.40), c * vec3(0.55, 0.60, 0.66), 0.55);
	return mix(c, dark, frame * mix(0.55, 0.32, back));
}

// a wheel with teeth: 1 on it
float wheel(vec2 p, float r, float teeth, float a) {
	p = turn(a) * p;
	float d = length(p), t = atan(p.y, p.x);
	float rim = r + r * 0.055 * smoothstep(-0.25, 0.25, sin(t * teeth));
	float on = smoothstep(rim + 0.35, rim - 0.35, d);
	float hole = smoothstep(r * 0.80 + 0.35, r * 0.80 - 0.35, d) * smoothstep(r * 0.24 - 0.35, r * 0.24 + 0.35, d);
	float spoke = smoothstep(r * 0.075 + 0.35, r * 0.075 - 0.35, abs(sin(t * 2.5)) * d);
	return on * (1.0 - hole * (1.0 - spoke));
}

// a branch of blossom drawn round a wall: x ink of the wood, y flowers, z their hearts
vec3 branch(vec2 q) {
	float wood = 0.0;
	vec2 best = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		vec2 p = q + vec2(k * 97.0, 0.0);
		float y = 26.0 + 9.0 * k + 11.0 * sin(p.x * 0.031 + k) + 5.0 * sin(p.x * 0.083 + k * 2.0) + 2.2 * sin(p.x * 0.21);
		float w = 1.5 - 0.35 * k + 0.7 * grain(p * 0.03);
		wood = max(wood, smoothstep(w, w * 0.55, abs(q.y - y)) * smoothstep(0.24, 0.34, grain(vec2(p.x * 0.004 + k * 0.3, 0.2))));
		vec2 c = floor(p.xx / vec2(6.5));
		vec2 h = hash22(vec2(c.x, k * 7.0 + 3.0));
		vec2 f = vec2(p.x - (c.x + 0.5) * 6.5 + (h.x - 0.5) * 3.0, q.y - y - (h.y - 0.4) * 10.0);
		float r = length(f), a = atan(f.y, f.x) + h.x * 6.0;
		float petal = (1.35 + 0.75 * h.y) * (0.72 + 0.28 * abs(sin(a * 2.5)));
		best = max(best, vec2(smoothstep(petal, petal - 0.3, r), smoothstep(0.5, 0.25, r)) * step(0.28, fract(h.x * 7.0)));
	}
	return vec3(wood, best);
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	if (dot(n, rd) > 0.0) n = -n;
	vec2 q = vec2(UV.x * u_wide, UV.y);
	float up = UV.y / u_top;
	float over = COLOR.r;
	float nv = sat(abs(dot(n, rd)));
	vec3 light = sky_light(n) * PI + g_sun_col * (0.12 + 0.45 * sat(dot(n, g_sun_dir) * 0.6 + 0.4));
	float shine = pow(sat(dot(reflect(rd, n), g_sun_dir)), 24.0);
	float slow = grain(q * 0.0045);
	float mid = texture(g_noise, q * 0.021).g;
	vec3 c = vec3(0.5);
	float veil = 1.0;                       // how much air lies before it, as a share of the hour's

	if (u_kind == 0 || u_kind == 5) {
		// glass: the light of the room bent by its waves
		vec2 e = vec2(1.0, 0.0);
		float w0 = grain(q * vec2(0.0065, 0.0022)) + 0.4 * grain(q * vec2(0.021, 0.006));
		float wx = grain((q + e.xy) * vec2(0.0065, 0.0022)) + 0.4 * grain((q + e.xy) * vec2(0.021, 0.006));
		float wy = grain((q + e.yx) * vec2(0.0065, 0.0022)) + 0.4 * grain((q + e.yx) * vec2(0.021, 0.006));
		vec2 bend = vec2(wx - w0, wy - w0) * (u_kind == 0 ? 9.0 : 4.0);
		vec3 side = normalize(vec3(-n.z, 0.0, n.x) + 1e-4);
		vec3 through = normalize(rd + side * bend.x + vec3(0.0, bend.y, 0.0) - n * 0.05);
		vec3 tint = u_kind == 0 ? vec3(0.66, 0.90, 0.84) : vec3(0.90, 0.95, 0.98);
		c = room(through) * tint;
		// thick glass gathers colour where one looks along it, and light at its folds
		float edge = pow(max(1.0 - nv, 0.0), 3.0);
		vec3 deep = (u_kind == 0 ? vec3(0.10, 0.36, 0.31) : vec3(0.30, 0.42, 0.50)) * light * 0.55;
		c = mix(c, deep, sat(edge * 0.9 + 0.10));
		float fold = smoothstep(0.012, 0.055, abs(bend.x)) * 0.5;
		c += fold * mix(vec3(luma(light)), light, 0.6) * 0.09 * tint;
		// two tall windows of light on it
		float a = UV.x * TAU;
		float streak = band(fract(UV.x + 0.12 + 0.004 * w0), 0.5, 0.014) + 0.45 * band(fract(UV.x + 0.085), 0.5, 0.004);
		c += streak * smoothstep(0.02, 0.2, up) * smoothstep(1.0, 0.7, up) * (0.35 + 0.65 * mid) * light * 0.34;
		// bubbles that never got out
		vec2 cell = floor(q / vec2(15.0, 19.0));
		vec2 h = hash22(cell);
		vec2 f = (fract(q / vec2(15.0, 19.0)) - 0.2 - 0.6 * h) * vec2(15.0, 19.0);
		float r = length(f * vec2(1.0, 0.6)), s = 0.35 + 1.1 * h.x * h.x;
		float bubble = band(r, s, s * 0.45) * step(0.62, h.y);
		c += bubble * light * 0.22 * (0.4 + 0.6 * step(0.0, f.y));
		if (u_kind == 0) {
			// rings where it was turned, close under the shoulder
			float ring = band(fract(q.y / 13.0 + w0 * 0.1), 0.5, 0.10) * smoothstep(0.38, 0.55, up);
			c += (ring - 0.4 * band(fract(q.y / 13.0 + 0.12 + w0 * 0.1), 0.5, 0.10) * smoothstep(0.38, 0.55, up)) * light * 0.10;
		} else {
			// the stand it is set in
			float foot = smoothstep(9.0, 8.4, q.y);
			vec3 wood = mix(vec3(0.050, 0.020, 0.012), vec3(0.155, 0.062, 0.030), grain(q * vec2(0.012, 0.21))) * light * (0.75 + 0.5 * band(q.y, 7.4, 0.7));
			c = mix(c, wood, foot);
		}
		veil = 0.65;
	} else if (u_kind == 1) {
		// a shell: ribs that wind up and close, mother of pearl on them
		float rib = q.x / u_wide * 26.0 + up * 5.0 + 0.3 * slow;
		float k = fract(rib);
		float swell = sin(k * PI);
		float line = fract(q.y * 0.045 * (1.0 + up) + 0.7 * mid + swell * 0.5);
		float film = dot(rd, n) * 2.2 + rib * 0.17 + up * 1.7 + 0.8 * mid;
		vec3 pearl = 0.5 + 0.5 * cos(TAU * (film + vec3(0.02, 0.36, 0.62)));
		vec3 base = mix(vec3(0.80, 0.70, 0.62), vec3(0.86, 0.80, 0.78), slow);
		base = mix(base, vec3(0.62, 0.40, 0.33), 0.5 * smoothstep(0.35, 0.9, up) * mid);
		c = base * mix(vec3(1.0), pearl, 0.30) * (0.55 + 0.55 * swell) * (0.94 + 0.10 * smoothstep(0.2, 0.0, line));
		c *= light * 0.62;
		c += pearl * pow(abs(1.0 - nv), 2.0) * light * 0.12 + shine * g_sun_col * 0.10;
		// daylight comes through where it is thin
		c += vec3(1.0, 0.62, 0.42) * (luma(g_sun_col) * 0.055 + luma(g_amb_up) * 0.10) * smoothstep(0.25, 0.9, up) * swell;
	} else if (u_kind == 2) {
		// porcelain with a landscape in cobalt, a gold line at the rim, fine cracks
		vec3 glaze = mix(vec3(0.71, 0.75, 0.74), vec3(0.83, 0.83, 0.79), slow);
		float x = q.x;
		float far = 24.0 + 17.0 * grain(vec2(x * 0.0035, 0.13)) + 5.0 * grain(vec2(x * 0.018, 0.4));
		float near = 6.0 + 21.0 * grain(vec2(x * 0.0052, 0.71)) + 6.0 * grain(vec2(x * 0.026, 0.9));
		float stroke = 0.55 + 0.45 * grain(q * vec2(0.030, 0.11) + 0.2);
		float ink = smoothstep(0.8, -0.8, q.y - far) * smoothstep(far - 24.0, far, q.y) * 0.60 * stroke;
		ink = max(ink, smoothstep(0.6, -0.6, q.y - near) * smoothstep(near - 17.0, near, q.y) * 0.95 * stroke);
		// birds in a line, the moon
		vec2 b = vec2(mod(x, 212.0) - 90.0, q.y - 49.0);
		for (int i = 0; i < 5; i++) {
			vec2 o = b - vec2(float(i) * 5.2, 2.6 * abs(float(i) - 2.0));
			ink = max(ink, smoothstep(0.42, 0.15, abs(o.y - abs(o.x) * 0.55 + 0.09 * o.x * o.x)) * step(abs(o.x), 2.3) * 0.85);
		}
		ink = max(ink, band(length(vec2(mod(x + 60.0, 425.0) - 210.0, q.y - 55.0)), 7.0, 0.55) * 0.7);
		ink = max(ink, max(band(q.y, u_top - 9.0, 0.5), band(q.y, u_top - 11.4, 0.28)) * 0.8);
		vec3 cobalt = mix(vec3(0.115, 0.215, 0.50), vec3(0.030, 0.070, 0.27), ink);
		c = mix(glaze, cobalt, sat(ink));
		vec2 cr = texture(g_noise, q * 0.035).rg;
		c *= 1.0 - 0.13 * smoothstep(0.035, 0.0, abs(cr.x - cr.y));
		c *= light * 0.66;
		float gold = smoothstep(u_top - 5.0, u_top - 4.6, q.y);
		c = mix(c, vec3(0.86, 0.55, 0.18) * light * (0.5 + 0.35 * mid), gold);
		c += shine * g_sun_col * 0.35 + pow(max(1.0 - nv, 0.0), 4.0) * light * 0.14;
		c += band(fract(UV.x + 0.08), 0.5, 0.02) * smoothstep(0.35, 0.75, up) * light * 0.20 * (0.5 + 0.5 * mid);
	} else if (u_kind == 3) {
		// lacquered boards, and before them the works: wheels that turn a tooth at a time
		float board = fract(q.x / 23.0);
		vec3 wood = mix(vec3(0.085, 0.028, 0.016), vec3(0.24, 0.088, 0.042), grain(q * vec2(0.055, 0.0065) + floor(q.x / 23.0) * 0.37));
		c = wood * (1.0 - 0.65 * band(board, 0.0, 0.02) - 0.65 * band(board, 1.0, 0.02)) * light * 0.62;
		c += shine * g_sun_col * 0.12;
		float t = floor(TIME * 0.8) + smoothstep(0.0, 0.35, fract(TIME * 0.8));
		vec2 w = vec2(mod(q.x, u_wide / 3.0) - u_wide / 6.0, q.y);
		float a1 = wheel(w - vec2(-32.0, 36.0), 27.0, 32.0, t * 0.049);
		float a2 = wheel(w - vec2(12.5, 50.0), 17.5, 20.0, -t * 0.0785 + 0.08);
		float a3 = wheel(w - vec2(47.0, 29.0), 22.0, 26.0, t * 0.060);
		float shade_ = max(wheel(w - vec2(-29.5, 32.0), 27.0, 32.0, t * 0.049), max(wheel(w - vec2(15.0, 46.0), 17.5, 20.0, -t * 0.0785 + 0.08), wheel(w - vec2(49.5, 25.0), 22.0, 26.0, t * 0.060)));
		c *= 1.0 - 0.55 * shade_;
		float rr = min(length(w - vec2(-32.0, 36.0)), min(length(w - vec2(12.5, 50.0)), length(w - vec2(47.0, 29.0))));
		vec3 brass = mix(vec3(0.62, 0.36, 0.12), vec3(0.95, 0.66, 0.30), grain(vec2(rr * 0.09, 0.3))) * (0.75 + 0.35 * sin(atan(w.y - 36.0, w.x) * 2.0));
		c = mix(c, brass * light * 0.62 + shine * g_sun_col * 0.3, max(a1, max(a2, a3)));
		// inlay along the top
		float key = max(band(q.y, u_top - 5.0, 0.6), band(q.y, u_top - 15.0, 0.6));
		key = max(key, smoothstep(2.9, 2.5, abs(mod(q.x, 14.0) - 7.0) + abs(q.y - u_top + 10.0)));
		c = mix(c, vec3(0.90, 0.62, 0.26) * light * 0.6, key);
	} else if (u_kind == 4) {
		// a drum: red staves with rows of nails, and the skin above, bright as a lamp
		if (over < 0.5) {
			float stave = fract(q.x / 19.0);
			vec3 red = mix(vec3(0.165, 0.026, 0.016), vec3(0.310, 0.055, 0.030), grain(q * vec2(0.045, 0.006) + floor(q.x / 19.0) * 0.21));
			c = red * (1.0 - 0.5 * band(stave, 0.0, 0.03) - 0.5 * band(stave, 1.0, 0.03)) * light * 0.75 + shine * g_sun_col * 0.10;
			for (int i = 0; i < 2; i++) {
				vec2 s = vec2(mod(q.x + float(i) * 4.75, 9.5) - 4.75, q.y - u_top + 8.0 + float(i) * 8.0);
				float r = length(s);
				c = mix(c, vec3(0.80, 0.55, 0.24) * light * (0.45 + 0.35 * smoothstep(2.0, -2.0, s.x + s.y * -1.0)), smoothstep(2.7, 2.3, r));
				c *= 1.0 - 0.35 * band(r, 3.0, 0.5);
			}
			float gold = max(band(q.y, u_top - 24.0, 0.7), band(q.y, u_top * 0.12, 0.7));
			c = mix(c, vec3(0.86, 0.58, 0.24) * light * 0.6, gold);
		} else {
			float r = length(p.xz);
			float glow = exp(-pow(abs(length(p.xz - g_sun_dir.xz / max(g_sun_dir.y, 0.35) * 90.0) / 95.0), 2.0));
			float vein = smoothstep(0.06, 0.0, abs(texture(g_noise, p.xz * 0.0045).r - 0.5)) + 0.6 * smoothstep(0.05, 0.0, abs(texture(g_noise, p.xz * 0.0130).g - 0.5));
			vec3 skin = mix(vec3(0.96, 0.80, 0.56), vec3(0.82, 0.58, 0.36), smoothstep(30.0, 135.0, r) * 0.7 + 0.3 * mid);
			skin *= 1.0 - 0.10 * vein;
			c = skin * (g_amb_up * 0.85 + g_horizon * 0.35 + g_sun_col * (0.10 + 0.34 * glow));
			// three commas chasing each other, painted on the outer side
			vec2 t = p.xz / 62.0;
			float ink = 0.0;
			for (int i = 0; i < 3; i++) {
				vec2 s = turn(float(i) * TAU / 3.0) * t;
				float head = smoothstep(0.27, 0.25, length(s - vec2(0.46, 0.0)));
				float a = atan(s.y, s.x), l = length(s);
				float tail = smoothstep(0.02, 0.0, abs(l - 0.66 - 0.06 * a) - 0.20 * smoothstep(2.1, 0.0, a)) * step(0.0, a) * step(a, 2.1);
				ink = max(ink, max(head, tail));
			}
			c *= 1.0 - 0.42 * ink;
		}
		veil = 0.8;
	} else {
		// black lacquer strewn with gold, a branch in mother of pearl
		vec3 lac = mix(vec3(0.010, 0.009, 0.010), vec3(0.030, 0.022, 0.020), slow);
		c = lac * light + sky_seen(reflect(rd, n), 0.6) * (0.05 + 0.5 * pow(max(1.0 - nv, 0.0), 4.0));
		float dust = step(0.985 - 0.05 * smoothstep(0.45, 0.8, mid), hash12(floor(q * 1.6))) * smoothstep(0.3, 0.7, grain(q * 0.006 + 0.3));
		c += vec3(0.95, 0.62, 0.22) * dust * light * 0.35;
		vec3 b = branch(q * vec2(1.0, 0.86));
		c = mix(c, vec3(0.80, 0.50, 0.17) * light * (0.32 + 0.22 * mid), b.x);
		vec3 pearl = 0.62 + 0.38 * cos(TAU * (dot(rd, n) * 1.6 + q.x * 0.021 + vec3(0.0, 0.33, 0.62)));
		c = mix(c, pearl * light * 0.62, b.y);
		c = mix(c, vec3(0.86, 0.55, 0.18) * light * 0.6, max(b.z, band(q.y, u_top - 4.0, 1.0)));
	}

	// far things pale: the hour's own haze, a little more of it where the wall meets the land
	float layer = exp(-max(p.y, 0.0) / max(g_haze.z * 2.2, 6.0));
	float tau = d * (min(g_haze.x, 0.0045) * 1.15 + min(g_haze.y, 0.014) * 0.5 * layer) * veil + 0.10 * veil + 0.22 * layer;
	vec3 air = haze_col(normalize(vec3(rd.x, max(rd.y, 0.03), rd.z)));
	ALBEDO = mix(c, air, 1.0 - exp(-tau)) + wave_glow(p) * 0.2;
}
