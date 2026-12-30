// The cushion of cloud that carries whoever fell. It melts into what it touches, or the ground would cut it off in a straight line.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
#include "lib/air.gdshaderinc"
global uniform float g_time;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	mat4 face = mat4(INV_VIEW_MATRIX[0], vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = texture(g_noise, UV * vec2(0.7, 0.4) + vec2(g_time * 0.03, g_time * 0.05)).r;
	float b = texture(g_noise, UV * 1.7 - vec2(g_time * 0.05, 0.0)).g;
	ALBEDO = g_horizon * (0.92 + 0.14 * b);
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(u_depth, SCREEN_UV).r, 1.0);
	float behind = VERTEX.z - w.z / w.w;
	ALPHA = (1.0 - smoothstep(0.35, 0.95, length(q) + (0.5 - a) * 0.6 + (0.5 - b) * 0.3)) * smoothstep(0.0, 1.6, behind);
}
