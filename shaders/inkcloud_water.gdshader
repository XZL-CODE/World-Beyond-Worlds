// Water as a painter leaves it: mostly bare paper, a few long strokes of ink and azurite running with the stream.
// UV: x across 0..1, y metres along. UV2.x: how steeply it falls, 0 still, 1 a waterfall.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, blend_mix, world_vertex_coords;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
global uniform float g_time;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 v_pos;
varying float v_fall;

void vertex() {
	v_pos = VERTEX;
	v_fall = UV2.x;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float run = mix(0.9, 7.5, v_fall);
	float a = texture(g_noise, vec2(UV.x * 0.55, UV.y * mix(0.05, 0.016, v_fall) - g_time * run * 0.016)).r;
	float b = texture(g_noise, vec2(UV.x * 1.9 + 0.3, UV.y * mix(0.13, 0.026, v_fall) - g_time * run * 0.024)).g;
	float strokes = smoothstep(0.46, 0.66, a * 0.6 + b * 0.4);
	vec3 deep = mix(vec3(0.030, 0.085, 0.115), vec3(0.16, 0.24, 0.27), v_fall);
	vec3 foam = vec3(0.80, 0.80, 0.77);
	vec3 c = mix(deep, foam, mix(0.10 + 0.35 * strokes, 0.45 + 0.55 * strokes, v_fall));
	float z = texture(u_depth, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float behind = -q.z / q.w + VERTEX.z;
	c = mix(c, foam, (1.0 - v_fall) * smoothstep(0.45, 0.05, behind) * (0.4 + 0.6 * b));
	float hem = smoothstep(0.0, 0.22, UV.x + (b - 0.5) * 0.2) * smoothstep(0.0, 0.22, 1.0 - UV.x + (a - 0.5) * 0.2);
	vec3 n = normalize(vec3(a - 0.5, 2.5, b - 0.5));
	n = mix(n, normalize(vec3(-(v_pos - eye).xz, 1.0).xzy), v_fall * 0.7);
	vec3 rd = normalize(v_pos - eye);
	ALBEDO = hushed(c, v_pos.xz);
	ROUGHNESS = mix(0.18, 0.9, v_fall);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	IRRADIANCE = vec4(sky_light(n), 1.0);
	RADIANCE = vec4(sky_seen(reflect(rd, n), 0.3) * (1.0 - v_fall * 0.8), 1.0);
	FOG = haze_at(eye, v_pos, 0.0);
	ALPHA = mix(1.0, hem * (0.55 + 0.45 * strokes) * smoothstep(-4.0, 26.0, v_pos.y - g_sky.w), v_fall);
	v_sun = far_sun(v_pos);
	v_trans = 0.6;
}
WBW_LIGHT
