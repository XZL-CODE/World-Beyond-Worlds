// The small animals, all in one program: on a first start every lit program is compiled while somebody waits. The material says which of
// them it draws (core/life.gd).
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "life.gdshaderinc"

uniform int u_animal = 0;
const int BIRD = 0;
const int CRAB = 1;
const int FISH = 2;
const int FLUTTER = 3;
const int PERCH = 4;
uniform float u_cell = 46.0;                         // how far apart the homes of those are that are always near the traveller

// Birds on the wing: gulls, swallows, cranes far off, ink birds, paper cranes. They circle their home on a path that never quite repeats.
// Own numbers: when it started, how wide it flies, how high, which way round and how fast.
uniform vec4 u_fly = vec4(8.0, 30.0, 12.0, 0.4);     // metres a second, width of the circle, how much it rises and falls, how much it beats
uniform vec4 u_beat = vec4(3.2, 0.55, 0.18, 0.0);    // beats a second, how wide, wings held up in a glide, 1 stiff paper
uniform float u_line = 0.0;                          // 1: they fly together in a wedge

vec3 way_bird(vec3 home, vec4 own, float t) {
	float r = u_fly.y * (0.55 + 0.75 * own.y);
	float turn = own.w < 0.5 ? -1.0 : 1.0;
	vec2 slip = vec2(0.0);
	if (u_line > 0.5) {
		r = u_fly.y;
		turn = 1.0;
		float rank = floor(own.x * 16.0 + 0.5);
		float arm = mod(rank, 2.0) * 2.0 - 1.0;
		float back = ceil(rank * 0.5);
		slip = vec2(arm * back * 2.6 * u_size, back * 3.0 * u_size);
		own = vec4(0.3, 0.5, 0.4 + 0.02 * sin(t * 0.3 + rank), 0.6);
	}
	r += slip.x;
	float a = (own.x * TAU * 3.0 + t * u_fly.x * (0.8 + 0.4 * own.z) / (u_fly.y * 0.93)) * turn - slip.y / u_fly.y * turn;
	float wander = own.x * 40.0;
	vec3 p = vec3(cos(a) * r, 0.0, sin(a) * r * (0.7 + 0.3 * own.z));
	p.x += u_fly.y * 0.35 * sin(a * 0.37 + wander) + u_fly.y * 0.12 * sin(a * 2.3 + wander);
	p.z += u_fly.y * 0.35 * cos(a * 0.29 + wander * 1.3) + u_fly.y * 0.10 * sin(a * 1.9 + wander);
	p.y = u_fly.z * ((own.z - 0.5) * 1.2 + 0.5 * sin(a * 0.71 + wander) + 0.35 * sin(a * 1.7 + wander * 0.7));
	p += home;
	p.y = max(p.y, floor_y(p.xz) + 1.6 + own.y * 3.0);
	return p;
}

// Crabs on the sand. They keep their distance: how far a crab has run is worked out from where the traveller stands now, and its
// legs move by exactly that much. Come too fast and it is gone into the sand. Own numbers: look, size, chance, chance.

// Fish: small ones in shoals that turn together, koi that idle by themselves. They keep to water of the right depth.
// Own numbers: which shoal, place in it (two), chance.
uniform vec4 u_depth = vec4(-16.0, -9.0, -2.2, -1.2);   // the sea bed here, from too deep to too shallow
uniform vec3 u_shoal = vec3(1.7, 5.0, 0.9);              // how wide a shoal is, how wide it goes round, metres a second
uniform float u_koi = 0.0;
uniform float u_level = -1000.0;                         // of the water, if it is not the sea

vec3 way_fish(vec2 c, vec4 own, float shoal, float t) {
	float a = t * u_shoal.z / u_shoal.y * (shoal < 0.5 ? -1.0 : 1.0) + shoal * 40.0;
	vec2 p = c + vec2(cos(a), sin(a * 0.8 + shoal * 9.0)) * u_shoal.y + vec2(sin(a * 2.3), cos(a * 1.7)) * u_shoal.y * 0.3;
	float w = own.w * 40.0;
	p += (own.yz - 0.5) * 2.0 * u_shoal.x + 0.25 * u_shoal.x * vec2(sin(t * 0.7 + w), cos(t * 0.6 + w * 1.3));
	return vec3(p.x, 0.0, p.y);
}

// Butterflies and moths over grass and flowers. Own numbers: two of place, one of colour, one of chance.
uniform float u_moth = 0.0;           // 1: pale moths that go round their home, which is a lamp or a tree
uniform float u_beats = 7.0;
varying flat vec3 v_tone;

vec3 way_flutter(vec3 home, vec4 own, float t) {
	float w = own.w * 50.0;
	if (u_moth > 0.5) {
		float a = t * (0.9 + own.w) * (own.z < 0.5 ? -1.0 : 1.0) + w;
		float r = 0.7 + 1.6 * own.y + 0.5 * sin(t * 1.3 + w);
		return home + vec3(cos(a) * r, 0.7 * sin(t * 0.9 + w) + 0.35 * sin(t * 2.7 + w * 2.0) + (own.x - 0.3) * 2.0, sin(a) * r);
	}
	vec3 p = home + vec3(sin(t * 0.31 + w) * 2.6 + sin(t * 0.93 + w * 2.0) * 0.8, 0.0, cos(t * 0.27 + w * 1.4) * 2.6 + sin(t * 1.17 + w) * 0.7);
	p.y = land_y(p.xz) + 0.75 + 0.35 * sin(t * 0.6 + w) + 0.16 * sin(t * 3.1 + w) + 0.10 * sin(t * 5.3 + w * 3.0);
	return p;
}

// Birds that stand about until somebody comes too near: gulls on posts and rocks, songbirds in the grass.
// Own numbers: the moment it flew up (g_time, below 0 while it sits), which way it went, which way it looks, one of chance.
uniform float u_hops = 1.0;       // 1 songbirds hop about, 0 gulls stand
uniform float u_show = 0.0;       // which half of its life this mesh shows: 0 both, 1 only sitting, 2 only flying
uniform float u_fold = 1.0;       // the model has open wings that must be folded to sit

void vertex() {
	LIFE_START
	vec3 is = home;                  // where it is now, how it lies there, how large it is
	mat3 lies = mat3(1.0);
	float size = 0.0;
	if (u_animal == BIRD) {
		float t = g_time;
		const float STEP = 0.22;
		vec3 a = way_bird(home, own, t - STEP), b = way_bird(home, own, t), c = way_bird(home, own, t + STEP);
		vec3 f = unit(c - a, vec3(0.0, 0.0, -1.0));
		vec3 acc = (a + c - 2.0 * b) / (STEP * STEP);
		vec3 up = normalize(vec3(0.0, 9.8, 0.0) + vec3(acc.x, 0.0, acc.z) * 1.25);
		float near = distance(b, g_eye);
		size = u_size * (0.85 + 0.3 * own.y) * max(1.0, near / 130.0) * is_out(own.x);
		// some strokes, then a glide; more strokes when it climbs
		float work = sat(smoothstep(0.75 - u_fly.w, 1.0 - u_fly.w * 0.6, 0.5 + 0.5 * sin(t * 0.6 * (1.0 + own.z) + own.x * 50.0)) + f.y * 2.2);
		float ph = t * u_beat.x * TAU * (0.9 + 0.2 * own.z) + own.x * 60.0;
		if (part == 1.0) {
			float k = u_beat.y * mix(0.04, 1.0, work);
			float late = u_beat.w > 0.5 ? 0.0 : 0.85;
			beat(v, n, side, far, u_beat.z + k * sin(ph), u_beat.z * 0.3 + k * 1.15 * sin(ph - late));
			v.z += far * far * 0.10 * abs(v.x) * (1.0 - work) * (1.0 - u_beat.w);
		}
		b.y -= u_beat.y * 0.10 * work * sin(ph) * u_size;
		lies = facing(f, up);
		is = b;
	} else if (u_animal == CRAB) {
		const float ROOM = 5.0;
		float t = g_time;
		vec2 p = home.xz;
		// a short walk of its own, sideways, with rests
		float q = t * 0.16 + own.w * 20.0;
		float yaw = own.x * TAU;
		vec2 right = vec2(cos(yaw), -sin(yaw));
		float stroll = mix(hash12(vec2(floor(q), own.z)), hash12(vec2(floor(q) + 1.0, own.z)), smoothstep(0.0, 0.22, fract(q)));
		p += right * (stroll - 0.5) * 1.8;
		vec2 off = p - g_feet.xz;
		float d = length(off);
		float run = max(ROOM - d, 0.0) * smoothstep(3.0, 1.0, abs(home.y - g_feet.y));
		vec2 dir = off / max(d, 0.05);
		p += dir * run;
		float hide = smoothstep(1.4, 0.4, d);
		if (run > 0.01) {
			// it runs sideways
			float want = atan(-dir.y, dir.x);
			yaw = mix(yaw, want, smoothstep(0.0, 0.5, run));
		}
		float y = land_y(p);
		float steps = (run + stroll * 1.8) * 46.0;
		if (part == 4.0) {
			float ph = steps + CUSTOM0.z * TAU * 2.0;
			v.y += 0.012 * far * max(sin(ph), 0.0);
			v.x += side * 0.010 * far * cos(ph);
		}
		if (part == 3.0) v.y += 0.010 * smoothstep(-0.04, -0.09, v.z) * (0.5 + 0.5 * sin(t * 1.4 + own.z * 30.0)) * step(run, 0.02);
		vec3 up = land_normal(p, 1.0);
		lies = facing(normalize(cross(up, vec3(cos(yaw), 0.0, -sin(yaw)))), up);
		size = u_size * (0.7 + 0.6 * own.y) * is_out(own.z) * step(g_sky.w - 0.25, y);
		is = vec3(p.x, y - hide * 0.10, p.y);
	} else if (u_animal == FISH) {
		float shoal = own.x;
		vec3 h = near_home(hash22(vec2(shoal * 91.7, 3.0)), u_cell);
		float top = u_level > -900.0 ? u_level : g_sky.w;
		float bed = land_y(h.xz) - top;
		float k = is_out(u_koi > 0.5 ? own.w : shoal) * h.y * smoothstep(u_depth.x, u_depth.y, bed) * smoothstep(u_depth.w, u_depth.z, bed);
		float t = g_time;
		vec3 a = way_fish(h.xz, own, shoal, t - 0.2), b = way_fish(h.xz, own, shoal, t), c = way_fish(h.xz, own, shoal, t + 0.2);
		// a foot on the shore sends them off
		vec2 off = b.xz - g_feet.xz;
		float shy = smoothstep(4.0, 1.5, length(off)) * (1.0 - u_koi);
		b.xz += normalize(off + 1e-3) * shy * 2.0;
		float deep = mix(0.28, 1.1, own.w) + 0.25 * sin(t * 0.3 + own.w * 30.0);
		float under = land_y(b.xz) - top;
		b.y = top - min(deep, max(-under * 0.6, 0.12));
		k *= step(under, -0.25);
		vec3 f = unit(vec3(c.x - a.x, 0.0, c.z - a.z), vec3(0.0, 0.0, -1.0));
		float ph = t * (u_koi > 0.5 ? 3.4 : 11.0) * (0.8 + 0.4 * own.z) + own.w * 50.0;
		float len = u_koi > 0.5 ? 0.30 : 0.12;
		v.x += len * 0.34 * far * sin(ph - v.z / len * 1.7) + len * 0.03 * sin(ph);
		if (u_koi > 0.5 && part == 1.0) v.y += 0.02 * far * sin(t * 2.0 + own.w * 20.0);
		lies = facing(f, vec3(0.0, 1.0, 0.0));
		size = u_size * (0.75 + 0.5 * own.w) * k;
		is = b;
	} else if (u_animal == FLUTTER) {
		float k = is_out(own.w);
		if (u_moth < 0.5) {
			vec3 h = near_home(own.xy, u_cell);
			home = vec3(h.x, 0.0, h.z);
			float lush = textureLod(g_mask, h.xz / g_land.x + 0.5, 0.0).g;
			k *= h.y * smoothstep(0.30, 0.50, lush) * smoothstep(0.6, 1.2, land_y(h.xz) - g_sky.w);
		}
		float t = g_time;
		vec3 a = way_flutter(home, own, t - 0.06), b = way_flutter(home, own, t), c = way_flutter(home, own, t + 0.06);
		vec3 f = unit(vec3(c.x - a.x, (c.y - a.y) * 0.35, c.z - a.z), vec3(0.0, 0.0, -1.0));
		// it rests now and then in the air with its wings half closed
		float ph = t * u_beats * TAU * (0.8 + 0.4 * own.z) + own.w * 90.0;
		float open = 0.45 + 0.80 * sin(ph + 0.4 * sin(t * 2.0 + own.w * 9.0));
		if (part == 1.0 || part == 2.0) {
			beat(v, n, side, far, open + (part == 2.0 ? -0.12 : 0.0), open * 1.1);
		}
		size = u_size * (0.8 + 0.5 * own.z) * k * max(1.0, distance(b, g_eye) / 14.0);
		v_tone = own.z < 0.35 ? vec3(0.95, 0.94, 0.88) : own.z < 0.6 ? vec3(0.92, 0.80, 0.38) : own.z < 0.8 ? vec3(0.36, 0.50, 0.86) : vec3(0.60, 0.46, 0.80);
		if (u_moth > 0.5) v_tone = vec3(0.95);
		lies = facing(f, vec3(0.0, 1.0, 0.0));
		is = b;
	} else if (u_animal == PERCH) {
		float t = g_time;
		float gone = own.x < 0.0 ? -1.0 : mod(t - own.x + 14400.0, 14400.0);     // Sky3D.ROUND
		float fly = gone < 0.0 ? 0.0 : 1.0;
		is = home;
		float yaw = own.z * TAU;
		float nod = 0.0;
		size = u_size * (0.9 + 0.25 * own.w) * is_out(own.w);
		if (fly < 0.5) {
			if (u_hops > 0.5) {
				float beatlong = 1.1 + own.w;
				float q = t / beatlong + own.w * 17.0;
				float i = floor(q);
				vec2 p0 = hash22(vec2(i, own.w * 91.0)) - 0.5, p1 = hash22(vec2(i + 1.0, own.w * 91.0)) - 0.5;
				float k = smoothstep(0.0, 0.16, fract(q));
				is.xz += mix(p0, p1, k) * 1.5;
				is.y = land_y(is.xz) + 4.0 * k * (1.0 - k) * 0.12 + 0.045 * u_size;
				yaw = atan(p0.x - p1.x, p0.y - p1.y) + 0.5 * sin(floor(t * 1.7 + own.w * 9.0) * 2.4) * step(0.4, fract(q));
				nod = -0.7 * smoothstep(0.55, 0.62, fract(q)) * smoothstep(0.9, 0.82, fract(q)) * (0.6 + 0.4 * sin(t * 16.0)) * step(0.45, hash12(vec2(i, 5.0)));
			} else {
				yaw += 0.5 * sin(floor(t * 0.35 + own.w * 9.0) * 2.4);
				nod = 0.05 * sin(t * 0.8 + own.w * 30.0);
			}
			if (part == 1.0) {
				v = mix(v, vec3(side * (0.021 + 0.004 * far), 0.012 - 0.010 * far, v.z * 0.62 + 0.006 + 0.062 * far), u_fold);
				n = mix(n, vec3(side * 0.8, 0.6, 0.0), u_fold);
			}
			// gulls turn their heads
			if (u_hops < 0.5 && v.y > 0.28) v.xz = spin(0.8 * sin(floor(t * 0.5 + own.w * 20.0) * 1.9)) * (v.xz + vec2(0.0, 0.10)) - vec2(0.0, 0.10);
			lies = facing(vec3(-sin(yaw), nod, -cos(yaw)) / sqrt(1.0 + nod * nod), vec3(0.0, 1.0, 0.0));
			if (u_show > 1.5) size = 0.0;
		} else {
			vec2 dir = vec2(cos(own.y), sin(own.y));
			float sway = sin(gone * 2.1 + own.w * 20.0);
			float quick = u_hops > 0.5 ? 6.5 : 7.5;
			float run = quick * (gone - 0.35 * (1.0 - exp(-gone * 2.5)));
			is += vec3(dir.x, 0.0, dir.y) * run + vec3(-dir.y, 0.0, dir.x) * sway * min(gone, 3.0) * 0.8;
			is.y += 9.0 * (1.0 - exp(-gone * 0.55)) + gone * 0.6 + 0.3;
			vec3 f = normalize(vec3(dir.x, 0.75 * exp(-gone * 0.55) + 0.1, dir.y) + vec3(-dir.y, 0.0, dir.x) * cos(gone * 2.1 + own.w * 20.0) * 0.35);
			float ph = gone * TAU * (u_hops > 0.5 ? 9.0 : 3.6);
			if (part == 1.0) beat(v, n, side, far, 0.15 + 0.9 * sin(ph), 0.95 * sin(ph - 0.8));
			if (part == 4.0) v *= smoothstep(0.6, 0.2, gone);
			lies = facing(f, vec3(0.0, 1.0, 0.0));
			size *= smoothstep(16.0, 11.0, gone);
			if (u_show > 0.5 && u_show < 1.5) size = 0.0;
		}
	}
	LIFE_END(is, lies, size)
}

void fragment() {
	vec3 c = v_c;
	float rough = 0.8;
	float thin = v_aux.y * 0.8 + 0.15;
	if (u_animal == FISH) {
		rough = 0.4;
		thin = v_aux.y;
		if (u_koi > 0.5) {
			// white, gold or slate, in patches laid over the back
			vec2 q = v_rest.xz * vec2(3.2, 1.5) + v_own.w * 17.0;
			float p = texture(g_noise, q).r * 0.6 + texture(g_noise, q * 2.0).g * 0.4;
			vec3 first = v_own.z < 0.45 ? vec3(0.62, 0.33, 0.07) : v_own.z < 0.75 ? vec3(0.055, 0.065, 0.085) : vec3(0.60, 0.50, 0.24);
			float much = v_own.z < 0.15 ? 0.40 : 0.53;
			c = mix(c, first, smoothstep(much, much + 0.04, p) * step(-0.02, v_rest.y + 0.03));
			c *= 0.84 + 0.22 * sin(v_rest.z * 260.0) * sin(v_rest.x * 300.0);
		}
	} else if (u_animal == FLUTTER) {
		rough = 0.9;
		thin = v_aux.y;
		if (v_aux.w > 0.2) {
			float vein = 0.86 + 0.14 * sin(atan(v_rest.z + 0.004, abs(v_rest.x) + 0.003) * 20.0);
			c *= v_tone * vein * mix(1.0, 0.55, smoothstep(0.0030, 0.0018, length(vec2(abs(v_rest.x) - 0.021, v_rest.z + 0.012))));
		}
	}
	LIFE_FRAGMENT(rough, thin)
	if (u_animal == FISH) EMISSION += u_tint.rgb * u_glow * (0.4 + 0.6 * v_c);
	BASK
}
WBW_LIGHT
