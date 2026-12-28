// A soft point of light that breathes: on a cold lamp, on something to pick up. Or, laid flat, a ring that breathes on a stone.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
float bell(float x) { return exp(-x * x); }
global uniform float g_lamps;
instance uniform vec4 i_color = vec4(1.0, 0.72, 0.36, 1.0);  // colour, strength
instance uniform vec4 i_gleam = vec4(0.4, 0.7, 0.0, 0.0);    // width, breaths per second, beat, 1 for a flat ring
varying vec3 v_pos;
varying flat float v_near;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	vec2 q = UV - 0.5;
	float d = distance(CAMERA_POSITION_WORLD, p);
	float px = d * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = i_gleam.x * length(MODEL_MATRIX[1].xyz);
	if (i_gleam.w > 0.5) {
		p += (MODEL_MATRIX * vec4(q.x, 0.0, q.y, 0.0)).xyz * i_gleam.x;
	} else {
		w = max(w, min(px * 13.0, w * 9.0));
		p += (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * w + INV_VIEW_MATRIX[2].xyz * 0.12;
	}
	v_near = 1.0 - smoothstep(0.55, 1.0, d / (190.0 + 170.0 * i_gleam.x));
	VERTEX = p;
	v_pos = p;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float breath = 0.5 + 0.5 * sin(TIME * i_gleam.y * TAU + i_gleam.z);
	float g;
	if (i_gleam.w > 0.5) {
		float grain = texture(g_noise, q * 0.35 + i_gleam.z).r;
		g = bell((r - 0.80) / 0.035) * (0.35 + 0.65 * breath) * (0.6 + 0.8 * grain);
		g += bell((r - 0.80) / 0.13) * 0.22 * breath;
		g += smoothstep(0.8, 0.0, r) * 0.05 * breath;
	} else {
		// a glint that opens and closes, longer up and down than across
		float core = exp(-r * r * 26.0);
		float soft = pow(max(1.0 - r, 0.0), 3.0);
		vec2 k = abs(q);
		float cross_v = exp(-k.x * 34.0) * pow(max(1.0 - k.y, 0.0), 3.0);
		float cross_h = exp(-k.y * 34.0) * pow(max(1.0 - k.x * 1.7, 0.0), 3.0);
		g = (core + 0.22 * soft) * (0.25 + 0.75 * breath) + (cross_v + cross_h) * breath * breath * breath * 0.8 * step(0.01, i_gleam.y);
	}
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	vec3 c = mix(i_color.rgb, vec3(1.0, 0.93, 0.8), sat(g * 0.8) * (1.0 - 0.7 * i_gleam.w));
	ALBEDO = c * g * i_color.a * v_near * mix(1.4, 0.5, g_lamps) * (1.0 - air.a);
	ALPHA = sat(g * i_color.a * v_near) * 0.35;
	PREMUL_ALPHA_FACTOR = 1.0;
}
