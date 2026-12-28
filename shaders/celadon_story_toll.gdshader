// What one sees of a bell that rings: a warm breath round it and rings that open and thin out, always turned to the eye.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;
#include "lib/air.gdshaderinc"
instance uniform vec4 i_toll = vec4(0.0, 0.0, 9.0, 0.0);   // glow that stays, strength of the stroke, seconds since it, radius
instance uniform vec3 i_tint = vec3(1.0, 0.76, 0.42);
varying vec2 v_uv;
varying vec3 v_mid;

void vertex() {
	v_mid = MODEL_MATRIX[3].xyz;
	v_uv = UV * 2.0 - 1.0;
	VERTEX = v_mid + (INV_VIEW_MATRIX[0].xyz * v_uv.x + INV_VIEW_MATRIX[1].xyz * v_uv.y) * i_toll.w;
}

void fragment() {
	float r = length(v_uv);
	float a = atan(v_uv.y, v_uv.x);
	float grain = texture(g_noise, vec2(a * 0.5, r * 0.4 - i_toll.z * 0.1)).r;
	float t = i_toll.z;
	float g = 0.0;
	for (int i = 0; i < 3; i++) {
		float s = t - float(i) * 0.22;
		float front = 1.0 - exp(-s * 1.7);
		float wide = 0.022 + 0.03 * front;
		float line = (r - front * 0.94) / wide;
		g += step(0.0, s) * exp(-line * line) * exp(-s * 1.9) * (0.55 + 0.6 * grain) * (1.0 - 0.25 * float(i));
	}
	g = g * i_toll.y * 0.75 + (i_toll.x * 0.40 + i_toll.y * exp(-t * 3.0) * 0.5) * exp(-r * r * 26.0);
	g *= smoothstep(1.0, 0.8, r);
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_mid, 0.0);
	ALBEDO = i_tint * g * (1.0 - air.a) * 1.25;
	ALPHA = clamp(g, 0.0, 1.0) * 0.15;
	PREMUL_ALPHA_FACTOR = 1.0;
}
