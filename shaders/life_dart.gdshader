// Dragonflies: they hang in the air over shallow water, then are somewhere else. Own numbers: two of place, colour, chance.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "life.gdshaderinc"

uniform float u_cell = 44.0;
uniform float u_round = 0.0;          // above 0: they keep to their home, within this many metres

vec3 stop_at(vec3 home, vec4 own, float i) {
	vec2 h = hash22(vec2(i, own.w * 77.0));
	float r = u_round > 0.0 ? u_round : 5.0;
	vec3 p = home + vec3(h.x - 0.5, 0.0, h.y - 0.5) * 2.0 * r;
	p.y = (u_round > 0.0 ? max(home.y, land_y(p.xz)) : floor_y(p.xz)) + 0.35 + hash12(vec2(i, own.w * 13.0)) * 1.1;
	return p;
}

void vertex() {
	LIFE_START
	float k = is_out(own.w);
	if (u_round <= 0.0) {
		vec3 h = near_home(own.xy, u_cell);
		float bed = land_y(h.xz) - g_sky.w;
		home = vec3(h.x, 0.0, h.z);
		k *= h.y * smoothstep(-3.0, -1.6, bed) * smoothstep(1.4, 0.5, bed);
	}
	float q = g_time / (1.3 + own.z) + own.w * 31.0;
	float i = floor(q);
	vec3 a = stop_at(home, own, i), b = stop_at(home, own, i + 1.0);
	float go = smoothstep(0.0, 0.30, fract(q));
	vec3 at = mix(a, b, go);
	at.y += 0.05 * sin(g_time * 3.0 + own.w * 40.0);
	vec3 f = unit(vec3(b.x - a.x, 0.0, b.z - a.z), vec3(0.0, 0.0, -1.0));
	f = normalize(f + vec3(0.0, 0.25 * go * (1.0 - go) * -4.0, 0.0));
	if (part == 1.0 || part == 2.0) {
		float w = 0.42 * sin(g_time * 95.0 + (part == 2.0 ? 2.4 : 0.0) + own.w * 60.0);
		beat(v, n, side, far, w, w);
	}
	float s = u_size * (0.85 + 0.3 * own.z) * k * max(1.0, distance(at, g_eye) / 12.0);
	mat3 m = facing(f, vec3(0.0, 1.0, 0.0));
	LIFE_END(at, m, s)
	if (part == 0.0) v_c *= own.z < 0.5 ? vec3(1.0) : vec3(1.5, 1.05, 0.45);
}

void fragment() {
	vec3 c = v_c;
	float wing = step(0.2, v_aux.w);
	LIFE_FRAGMENT(0.35, v_aux.y)
	ALPHA = mix(1.0, 0.34 + 0.4 * step(0.86, v_aux.x), wing);
	BASK
}
WBW_LIGHT
