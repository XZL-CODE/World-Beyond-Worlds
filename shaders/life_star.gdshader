// Falling stars: slow, long and gold. Every square is one star that waits its turn. UV -1..1.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled, blend_add, fog_disabled;
#include "life.gdshaderinc"
uniform float u_every = 25.0;          // seconds from one to the next
uniform int u_count = 4;
varying float v_k;

void vertex() {
	float i = float(VERTEX_ID / 4);
	float whole = u_every * float(u_count);
	float q = (g_time + i * u_every) / whole;
	float turn = floor(q);
	float t = fract(q) * whole / 4.2;                        // it burns for this long
	vec2 h = hash22(vec2(i * 7.0 + turn, 61.0)), g = hash22(vec2(i * 7.0 + turn, 67.0));
	float a = h.x * TAU;
	float e = 0.38 + 0.55 * h.y;
	vec3 from = vec3(cos(a) * cos(e), sin(e), sin(a) * cos(e));
	vec3 aside = normalize(cross(from, vec3(0.0, 1.0, 0.0)));
	vec3 go = normalize(aside * (g.x < 0.5 ? -1.0 : 1.0) - cross(aside, from) * -1.0 * (0.25 + 0.5 * g.y));
	const float FAR = 1500.0;
	float head = t * 0.42;
	float tail = max(head - 0.16 * smoothstep(0.0, 0.4, t), 0.0);
	float s = mix(tail, head, UV.y * 0.5 + 0.5);
	vec3 d = normalize(from + go * s);
	vec3 side = normalize(cross(d, go));
	v_k = smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.65, t) * step(t, 1.0) * u_out;
	v_pos = g_eye + (d + side * UV.x * 0.0030) * FAR;
	VERTEX = v_k > 0.001 ? v_pos : vec3(0.0);
}

void fragment() {
	float y = max(UV.y * 0.5 + 0.5, 0.0);
	float a = exp(-UV.x * UV.x * mix(28.0, 6.0, smoothstep(0.93, 1.0, y))) * pow(max(y, 0.0), 2.5) * smoothstep(1.0, 0.985, y);
	ALBEDO = mix(vec3(1.0, 0.62, 0.26), vec3(1.0, 0.94, 0.80), smoothstep(0.8, 1.0, y)) * a * v_k * 1.5;
}
