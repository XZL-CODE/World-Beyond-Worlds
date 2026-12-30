// Fireflies: points of light over the grass that swell and go out, each in its own time. Every square is one; UV -1..1.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled, blend_add, fog_disabled;
#include "life.gdshaderinc"
uniform float u_cell = 60.0;
uniform float u_wet = 0.0;            // 1: they like to be over the water too
uniform vec4 u_color : source_color = vec4(0.80, 0.95, 0.40, 1.0);
varying float v_on;

void vertex() {
	float i = float(VERTEX_ID / 4);
	vec4 own = vec4(hash22(vec2(i, 1.0)), hash22(vec2(i, 2.0)));
	vec3 h = near_home(own.xy, u_cell);
	float w = own.w * 60.0;
	float t = g_time;
	vec2 p = h.xz + vec2(sin(t * 0.21 + w) * 1.8 + sin(t * 0.67 + w) * 0.5, cos(t * 0.18 + w * 1.7) * 1.8 + cos(t * 0.59 + w) * 0.5);
	float ground = land_y(p) - g_sky.w;
	float lush = textureLod(g_mask, p / g_land.x + 0.5, 0.0).g;
	float y = max(ground, 0.0) + g_sky.w + 0.35 + 1.5 * own.z * own.z + 0.25 * sin(t * 0.5 + w);
	float on = pow(max(0.5 + 0.5 * sin(t * (0.8 + 0.7 * own.z) + w), 0.0), 3.0);
	on *= h.y * is_out(own.w) * max(smoothstep(0.22, 0.45, lush) * smoothstep(0.2, 0.7, ground), u_wet * smoothstep(-6.0, -1.0, ground));
	vec3 at = vec3(p.x, y, p.y);
	float d = distance(at, g_eye);
	float s = (0.11 + 0.0035 * d) * step(0.002, on);
	v_on = on * smoothstep(0.8, 2.0, d);
	v_pos = at + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * s;
	VERTEX = v_pos;
}

void fragment() {
	float r = length(UV);
	float a = exp(-r * r * 60.0) * 2.2 + exp(-r * r * 7.0) * 0.30 * smoothstep(1.0, 0.6, r);
	vec3 c = mix(u_color.rgb, vec3(1.0, 1.0, 0.85), exp(-r * r * 90.0));
	ALBEDO = c * a * v_on * (1.0 - hush_at(v_pos.xz)) * 0.9;
	ALPHA = 1.0 - haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0).a;
}
