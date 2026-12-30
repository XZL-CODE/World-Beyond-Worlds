// Butterflies and moths over grass and flowers. Own numbers: two of place, one of colour, one of chance.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "life.gdshaderinc"

uniform float u_cell = 46.0;
uniform float u_moth = 0.0;           // 1: pale moths that go round their home, which is a lamp or a tree
uniform float u_beats = 7.0;
varying flat vec3 v_tone;

vec3 way(vec3 home, vec4 own, float t) {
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

void vertex() {
	LIFE_START
	float k = is_out(own.w);
	if (u_moth < 0.5) {
		vec3 h = near_home(own.xy, u_cell);
		home = vec3(h.x, 0.0, h.z);
		float lush = textureLod(g_mask, h.xz / g_land.x + 0.5, 0.0).g;
		k *= h.y * smoothstep(0.30, 0.50, lush) * smoothstep(0.6, 1.2, land_y(h.xz) - g_sky.w);
	}
	float t = g_time;
	vec3 a = way(home, own, t - 0.06), b = way(home, own, t), c = way(home, own, t + 0.06);
	vec3 f = unit(vec3(c.x - a.x, (c.y - a.y) * 0.35, c.z - a.z), vec3(0.0, 0.0, -1.0));
	// it rests now and then in the air with its wings half closed
	float ph = t * u_beats * TAU * (0.8 + 0.4 * own.z) + own.w * 90.0;
	float open = 0.45 + 0.80 * sin(ph + 0.4 * sin(t * 2.0 + own.w * 9.0));
	if (part == 1.0 || part == 2.0) {
		beat(v, n, side, far, open + (part == 2.0 ? -0.12 : 0.0), open * 1.1);
	}
	float s = u_size * (0.8 + 0.5 * own.z) * k * max(1.0, distance(b, g_eye) / 14.0);
	v_tone = own.z < 0.35 ? vec3(0.95, 0.94, 0.88) : own.z < 0.6 ? vec3(0.92, 0.80, 0.38) : own.z < 0.8 ? vec3(0.36, 0.50, 0.86) : vec3(0.60, 0.46, 0.80);
	if (u_moth > 0.5) v_tone = vec3(0.95);
	mat3 m = facing(f, vec3(0.0, 1.0, 0.0));
	LIFE_END(b, m, s)
}

void fragment() {
	vec3 c = v_c;
	if (v_aux.w > 0.2) {
		float vein = 0.86 + 0.14 * sin(atan(v_rest.z + 0.004, abs(v_rest.x) + 0.003) * 20.0);
		c *= v_tone * vein * mix(1.0, 0.55, smoothstep(0.0030, 0.0018, length(vec2(abs(v_rest.x) - 0.021, v_rest.z + 0.012))));
	}
	LIFE_FRAGMENT(0.9, v_aux.y)
}
WBW_LIGHT
