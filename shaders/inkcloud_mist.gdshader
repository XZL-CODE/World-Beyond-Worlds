// A brushful of mist: a soft patch that always turns to the eye, thinner where it touches things. CUSTOM: phase, strength, kind.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
#include "lib/air.gdshaderinc"
global uniform float g_time;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float u_reach = 900.0;
uniform float u_level = 1.0;
varying vec3 v_pos;
varying flat vec4 v_kind;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	v_kind = INSTANCE_CUSTOM;
	float t = g_time * 0.02 + v_kind.x * 6.28;
	at.xz += vec2(sin(t), cos(t * 0.8)) * size.x * 0.10;
	at.y += (0.5 + 0.5 * sin(t * 1.7)) * size.y * 0.12;
	vec3 to = CAMERA_POSITION_WORLD - at;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), cross(normalize(to), side), 0.6));
	v_pos = at + side * VERTEX.x * size.x + up * VERTEX.y * size.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_pos, 1.0);
	VERTEX = (inverse(MODELVIEW_MATRIX) * VIEW_MATRIX * vec4(v_pos, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 drift = vec2(v_kind.x * 7.0 + g_time * 0.0035, v_kind.x * 3.0 - g_time * 0.0012);
	float a = texture(g_noise, UV * vec2(0.42, 0.20) + drift).r;
	float b = texture(g_noise, UV * vec2(1.10, 0.62) + drift * 1.7).g;
	float body = 1.0 - smoothstep(0.15, 1.0, length(q * vec2(1.0, 1.05 + 0.3 * q.y)) + (0.5 - a) * 0.9 + (0.5 - b) * 0.35);
	vec2 rim = 1.0 - smoothstep(vec2(0.62), vec2(0.98), abs(q));      // never the edge of the card
	body *= rim.x * rim.y;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	float z = texture(u_depth, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float behind = -w.z / w.w - d * dot((v_pos - eye) / d, -INV_VIEW_MATRIX[2].xyz);
	vec3 c = (g_amb_up + g_amb_side) * 0.29 + g_sun_col * (0.13 + 0.08 * pow(sat(dot((v_pos - eye) / d, g_sun_dir)), 3.0));
	c *= u_level;
	vec4 haze = haze_at(eye, v_pos, 0.0);
	ALBEDO = mix(c, haze.rgb, haze.a);
	ALPHA = body * v_kind.y * smoothstep(0.0, 14.0, behind) * smoothstep(6.0, 40.0, d) * (1.0 - smoothstep(u_reach * 0.7, u_reach, d));
}
