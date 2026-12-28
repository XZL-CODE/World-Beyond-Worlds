// Wisps of mist that lie on the water and in low places in the morning and drift off. Every square is one long wisp; UV -1..1.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "life.gdshaderinc"
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float u_cell = 260.0;
varying float v_a;
varying flat float v_seed;

void vertex() {
	float i = float(VERTEX_ID / 4);
	vec2 a = hash22(vec2(i, 41.0)), b = hash22(vec2(i, 43.0));
	v_seed = b.x;
	vec2 go = vec2(0.92, 0.39) * g_time * (0.3 + 0.5 * b.y);
	vec3 h = near_home(a + go / u_cell, u_cell);
	float d = distance(h.xz, g_eye.xz);
	float ground = floor_y(h.xz);
	float low = smoothstep(9.0, 2.0, ground - g_sky.w);
	vec2 size = vec2(18.0 + 26.0 * b.x, 2.2 + 2.6 * b.y);
	vec3 at = vec3(h.x, max(ground, g_sky.w) + size.y * 0.52 + 0.4, h.z);
	vec3 x = INV_VIEW_MATRIX[0].xyz;
	x = normalize(vec3(x.x, 0.0, x.z));
	v_a = h.y * low * is_out(b.x) * smoothstep(9.0, 34.0, d);
	v_pos = at + (x * UV.x * size.x + vec3(0.0, UV.y * size.y, 0.0)) * step(0.004, v_a);
	VERTEX = v_pos;
}

void fragment() {
	vec2 q = UV;
	float t = g_time * 0.012;
	float n = texture(g_noise, vec2(q.x * 0.30 + v_seed * 5.0 + t, q.y * 0.10 + v_seed)).r * 0.65 + texture(g_noise, vec2(q.x * 0.85 - t * 1.7, q.y * 0.30 + v_seed * 3.0)).g * 0.35;
	float shape = (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
	float a = smoothstep(0.42, 0.95, n * 0.75 + shape * 0.62) * shape;
	vec4 z = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(u_depth, SCREEN_UV, 0.0).r, 1.0);
	float behind = -z.z / z.w + VERTEX.z;
	a *= smoothstep(0.0, 5.0, behind) * smoothstep(0.0, 1.2, v_pos.y - g_sky.w + 0.2);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 c = mix(haze_col(rd), sky_light(vec3(0.0, 1.0, 0.0)) * 0.9 + g_sun_col * (0.10 + 0.12 * pow(sat(dot(rd, g_sun_dir)), 4.0)), 0.5);
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	ALBEDO = mix(c, air.rgb, air.a);
	ALPHA = sat(a * v_a * 0.55) * (1.0 - air.a * 0.6);
}
