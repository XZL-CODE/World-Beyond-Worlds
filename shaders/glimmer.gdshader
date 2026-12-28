// Glimmers: a mote with a bright heart that drifts, and above it, seen from a distance, a faint thread of light.
// INSTANCE_CUSTOM: beat, how much of it there is, warmth, free. UV2.x: 0 for the mote, 1 for the thread.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_lamps;
const float FAR = 230.0;
varying vec3 v_pos;
varying flat vec4 v_one;
varying flat float v_dist;

void vertex() {
	v_one = INSTANCE_CUSTOM;
	float beat = INSTANCE_CUSTOM.x * TAU;
	vec3 p = MODEL_MATRIX[3].xyz;
	float d = distance(CAMERA_POSITION_WORLD, p);
	v_dist = d;
	float px = d * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	if (INSTANCE_CUSTOM.y < 0.01 || d > FAR) {
		VERTEX = vec3(0.0, -9999.0, 0.0);
	} else {
		p += vec3(sin(TIME * 0.7 + beat) * 0.13, sin(TIME * 1.1 + beat * 2.0) * 0.10, cos(TIME * 0.6 + beat * 1.7) * 0.13) * INSTANCE_CUSTOM.w;
		vec2 q = UV - 0.5;
		if (UV2.x < 0.5) {
			float w = max(0.62, px * 9.0) * INSTANCE_CUSTOM.y;
			p += (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * w;
		} else {
			vec3 to = CAMERA_POSITION_WORLD - p;
			vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
			float h = mix(1.2, 6.0 + 5.0 * fract(INSTANCE_CUSTOM.x * 7.3), smoothstep(12.0, 90.0, d));
			p += side * q.x * max(0.05, px * 3.0) + vec3(sin(UV.y * 5.0 - TIME * 0.8 + beat) * 0.12 * UV.y, UV.y * h, 0.0);
		}
		VERTEX = p;
	}
	v_pos = VERTEX;
}

void fragment() {
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	air.a *= 0.7;
	float beat = v_one.x * TAU;
	float pulse = 0.86 + 0.14 * sin(TIME * 2.1 + beat);
	vec3 gold = mix(vec3(1.0, 0.66, 0.24), vec3(1.0, 0.86, 0.52), v_one.z);
	float seen = 1.0 - smoothstep(FAR * 0.6, FAR, v_dist);
	float g;
	float cover;
	vec3 c;
	if (UV2.x < 0.5) {
		vec2 q = (UV - 0.5) * 2.0;
		float r = length(q);
		float heart = exp(-r * r * 85.0);
		float body = exp(-r * r * 17.0);
		float halo = pow(max(1.0 - r, 0.0), 2.4);
		g = (heart * 1.7 + body * 0.62 + halo * 0.20) * pulse;
		c = mix(gold, vec3(1.0, 0.96, 0.86), sat(heart * 1.2));
		cover = sat(heart + body * 0.75) * 0.8;
	} else {
		float x = abs(UV.x - 0.5) * 2.0;
		g = (1.0 - x) * pow(max(1.0 - UV.y, 0.0), 1.6) * smoothstep(0.0, 0.05, UV.y) * smoothstep(9.0, 34.0, v_dist) * (0.12 + 0.2 * fract(v_one.x * 7.3)) * pulse * mix(0.9, 1.15, g_lamps);
		c = gold;
		cover = g * 0.35;
	}
	float k = v_one.y * seen;
	ALBEDO = c * g * k * mix(1.35, 0.72, g_lamps) * (1.0 - air.a);
	ALPHA = cover * k;
	PREMUL_ALPHA_FACTOR = 1.0;
}
