// A small white moth of light: two squares hinged in the middle that beat like wings.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "lib/air.gdshaderinc"
instance uniform float i_show = 1.0;
varying vec2 v_uv;

void vertex() {
	float beat = sin(TIME * 17.0) * 0.75 + 0.35;
	float side = VERTEX_ID < 4 ? -1.0 : 1.0;
	float x = UV.x * 0.5 + 0.5;
	VERTEX = vec3(side * x * cos(beat), x * sin(beat), UV.y) * 0.105;
	v_uv = vec2(x, UV.y);
}

void fragment() {
	vec2 p = v_uv;
	vec2 f = mat2(vec2(0.86, -0.5), vec2(0.5, 0.86)) * (p - vec2(0.46, -0.26));
	vec2 b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (p - vec2(0.32, 0.30));
	float wing = min(length(f * vec2(1.9, 3.4)), length(b * vec2(2.6, 3.0)));
	float shape = smoothstep(1.0, 0.86, wing);
	float body = smoothstep(1.0, 0.3, length(p * vec2(14.0, 2.6)));
	float halo = exp(-dot(p, p) * 5.0) * 0.22;
	float vein = 0.86 + 0.14 * sin(atan(p.y + 0.02, p.x + 0.02) * 22.0);
	vec3 pale = vec3(1.0, 0.93, 0.80);
	ALBEDO = pale * (0.72 * vein + 0.35 * body) + 0.15 * sky_light(vec3(0.0, 1.0, 0.0));
	ALPHA = clamp(max(max(shape * 0.92, body), halo) * i_show, 0.0, 1.0);
}
