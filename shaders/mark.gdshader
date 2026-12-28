// The small lantern-dot over someone who needs something. Always turned to the eye, never smaller than a few pixels.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_time;
instance uniform float i_show = 1.0;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	float d = distance(mid, CAMERA_POSITION_WORLD);
	float size = max(0.26, d * 0.0125) * (0.6 + 0.4 * i_show);
	mid.y += 0.035 * sin(g_time * 1.9 + mid.x);
	VERTEX = mid + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * size;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = UV * vec2(1.0, 1.0);
	float beat = 0.92 + 0.08 * sin(g_time * 2.4);
	float drop = length(p * vec2(1.0, 0.86)) / 0.36;
	float body = smoothstep(1.0, 0.86, drop);
	float cap = smoothstep(0.02, 0.0, max(abs(p.x) - 0.12, abs(abs(p.y) - 0.42) - 0.035));
	float halo = exp(-dot(p, p) * 7.0) * 0.42 * smoothstep(1.0, 0.7, length(p)) * beat;
	vec3 red = vec3(0.578, 0.032, 0.013);
	vec3 c = mix(red * 1.05, vec3(1.0, 0.34, 0.10) * 1.15, smoothstep(0.8, 0.0, drop) * 0.65 * beat);
	c = mix(vec3(0.85, 0.16, 0.05), c, body);
	c = mix(c, vec3(0.03, 0.02, 0.02), cap * (1.0 - body));
	ALBEDO = c;
	ALPHA = max(max(body, cap * 0.9), halo) * i_show;
}
