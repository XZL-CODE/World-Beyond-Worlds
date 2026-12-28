// Birds on the wing: gulls, swallows, cranes far off, ink birds, paper cranes. They circle their home on a path that never quite repeats.
// Own numbers: when it started, how wide it flies, how high, which way round and how fast.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "life.gdshaderinc"

uniform vec4 u_fly = vec4(8.0, 30.0, 12.0, 0.4);     // metres a second, width of the circle, how much it rises and falls, how much it beats
uniform vec4 u_beat = vec4(3.2, 0.55, 0.18, 0.0);    // beats a second, how wide, wings held up in a glide, 1 stiff paper
uniform float u_line = 0.0;                          // 1: they fly together in a wedge

vec3 way(vec3 home, vec4 own, float t) {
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

void vertex() {
	LIFE_START
	float t = g_time;
	const float STEP = 0.22;
	vec3 a = way(home, own, t - STEP), b = way(home, own, t), c = way(home, own, t + STEP);
	vec3 f = unit(c - a, vec3(0.0, 0.0, -1.0));
	vec3 acc = (a + c - 2.0 * b) / (STEP * STEP);
	vec3 up = normalize(vec3(0.0, 9.8, 0.0) + vec3(acc.x, 0.0, acc.z) * 1.25);
	float near = distance(b, g_eye);
	float s = u_size * (0.85 + 0.3 * own.y) * max(1.0, near / 130.0) * is_out(own.x);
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
	mat3 m = facing(f, up);
	LIFE_END(b, m, s)
}

void fragment() {
	vec3 c = v_c;
	LIFE_FRAGMENT(0.8, v_aux.y * 0.8 + 0.15)
}
WBW_LIGHT
