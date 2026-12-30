// Birds that stand about until somebody comes too near: gulls on posts and rocks, songbirds in the grass.
// Own numbers: the moment it flew up (g_time, below 0 while it sits), which way it went, which way it looks, one of chance.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "life.gdshaderinc"

uniform float u_hops = 1.0;       // 1 songbirds hop about, 0 gulls stand
uniform float u_show = 0.0;       // which half of its life this mesh shows: 0 both, 1 only sitting, 2 only flying
uniform float u_fold = 1.0;       // the model has open wings that must be folded to sit

void vertex() {
	LIFE_START
	float t = g_time;
	float gone = own.x < 0.0 ? -1.0 : mod(t - own.x + 14400.0, 14400.0);     // Sky3D.ROUND
	float fly = gone < 0.0 ? 0.0 : 1.0;
	vec3 at = home;
	float yaw = own.z * TAU;
	float nod = 0.0;
	float s = u_size * (0.9 + 0.25 * own.w) * is_out(own.w);
	mat3 m;
	if (fly < 0.5) {
		if (u_hops > 0.5) {
			float beatlong = 1.1 + own.w;
			float q = t / beatlong + own.w * 17.0;
			float i = floor(q);
			vec2 p0 = hash22(vec2(i, own.w * 91.0)) - 0.5, p1 = hash22(vec2(i + 1.0, own.w * 91.0)) - 0.5;
			float k = smoothstep(0.0, 0.16, fract(q));
			at.xz += mix(p0, p1, k) * 1.5;
			at.y = land_y(at.xz) + 4.0 * k * (1.0 - k) * 0.12 + 0.045 * u_size;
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
		m = facing(vec3(-sin(yaw), nod, -cos(yaw)) / sqrt(1.0 + nod * nod), vec3(0.0, 1.0, 0.0));
		if (u_show > 1.5) s = 0.0;
	} else {
		vec2 dir = vec2(cos(own.y), sin(own.y));
		float sway = sin(gone * 2.1 + own.w * 20.0);
		float quick = u_hops > 0.5 ? 6.5 : 7.5;
		float run = quick * (gone - 0.35 * (1.0 - exp(-gone * 2.5)));
		at += vec3(dir.x, 0.0, dir.y) * run + vec3(-dir.y, 0.0, dir.x) * sway * min(gone, 3.0) * 0.8;
		at.y += 9.0 * (1.0 - exp(-gone * 0.55)) + gone * 0.6 + 0.3;
		vec3 f = normalize(vec3(dir.x, 0.75 * exp(-gone * 0.55) + 0.1, dir.y) + vec3(-dir.y, 0.0, dir.x) * cos(gone * 2.1 + own.w * 20.0) * 0.35);
		float ph = gone * TAU * (u_hops > 0.5 ? 9.0 : 3.6);
		if (part == 1.0) beat(v, n, side, far, 0.15 + 0.9 * sin(ph), 0.95 * sin(ph - 0.8));
		if (part == 4.0) v *= smoothstep(0.6, 0.2, gone);
		m = facing(f, vec3(0.0, 1.0, 0.0));
		s *= smoothstep(16.0, 11.0, gone);
		if (u_show > 0.5 && u_show < 1.5) s = 0.0;
	}
	LIFE_END(at, m, s)
}

void fragment() {
	vec3 c = v_c;
	LIFE_FRAGMENT(0.8, v_aux.y * 0.8 + 0.15)
}
WBW_LIGHT
