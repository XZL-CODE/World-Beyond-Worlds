// Billows of mist round a middle: the bank a cushion of pine rides on, and the hand that catches whoever falls.
// VERTEX: the middle of a billow. UV: its corner, -1..1. COLOR: seed, width, how flat it lies, how dense.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
global uniform float g_time;
instance uniform vec4 i_billow = vec4(1.0, 1.0, 0.0, 0.0);   // how much of it is there, how wide it is open, how high its middle lies, 1 for the hand
varying vec3 v_pos;
varying vec3 v_out;
varying flat vec4 v_own;
varying flat float v_dense;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 c = VERTEX;
	v_own = COLOR;
	float t = g_time * (0.35 + 0.3 * COLOR.r) + COLOR.r * 40.0;
	vec3 away = c - mid;
	away.xz *= i_billow.y;
	away += vec3(sin(t), 0.6 * sin(t * 1.3 + 1.0), cos(t * 0.8)) * 0.10;
	c = mid + away;
	vec3 see = CAMERA_POSITION_WORLD - c;
	float d = length(see);
	see /= max(d, 0.01);
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), see) + vec3(1e-4, 0.0, 0.0));
	vec3 y = cross(see, x);
	float size = COLOR.g * 2.4 * mix(1.0, i_billow.y, 0.5);
	VERTEX = c + (x * UV.x + y * UV.y * mix(1.0, 0.5, COLOR.b)) * size;
	v_pos = VERTEX;
	v_out = normalize(vec3(away.x, away.y - i_billow.z + 0.2, away.z) + 1e-3);
	// what the hand has between the eye and the one it holds is thin
	float before = distance(CAMERA_POSITION_WORLD, mid + vec3(0.0, 0.5, 0.0)) - d;
	v_dense = COLOR.a * smoothstep(1.2, 3.6, d) * mix(1.0, 0.4, i_billow.w * smoothstep(0.0, 1.0, before));
}

void fragment() {
	vec2 q = UV;
	float r = length(q);
	vec2 w = UV * 0.16 + v_own.r * vec2(7.3, 3.1) + vec2(g_time * 0.006, -g_time * 0.012 * i_billow.w);
	float n = texture(g_noise, w).r * 0.6 + texture(g_noise, w * 2.6 + 0.3).g * 0.4;
	float a = smoothstep(0.98, 0.18, r + (0.5 - n) * 0.85);
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(u_depth, SCREEN_UV, 0.0).r, 1.0);
	float room = VERTEX.z - seen.z / seen.w;
	a = sat(a * v_dense * i_billow.x * smoothstep(0.0, 0.7, room));
	// lit as one round body: bright where it looks up and to the sun, cool below
	vec3 face = normalize((INV_VIEW_MATRIX * vec4(vec3(q * vec2(1.0, 0.8) + (n - 0.5) * 0.9, 0.55), 0.0)).xyz + v_out * 0.7);
	float day = sat(dot(face, g_sun_dir) * 0.55 + 0.42);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float through = pow(sat(dot(rd, g_sun_dir)), 5.0) * (1.0 - a);
	vec3 c = sky_light(face) * PI * mix(0.56, 0.48, i_billow.w) + g_sun_col * far_sun(v_pos) * (day * 0.17 + through * 0.3) + g_glow * 0.10;
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	ALBEDO = mix(c, air.rgb, air.a) * a;
	ALPHA = a;
	PREMUL_ALPHA_FACTOR = 1.0;
}
