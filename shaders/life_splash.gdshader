// Where rain lands: a ring on the water, a small crown on stone and earth. Each square is one drop, over and over, never twice in the
// same place. UV -1..1.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled, fog_disabled;
#include "life.gdshaderinc"
varying float v_t;
varying float v_a;
varying flat float v_ring;

void vertex() {
	int id = VERTEX_ID / 4;
	float i = float(id);
	float long = 0.55 + 0.4 * hash12(vec2(i, 3.0));
	float q = g_time / long + hash12(vec2(i, 5.0)) * 9.0;
	v_t = fract(q);
	const float CELL = 22.0;
	vec3 h = near_home(hash22(vec2(i, floor(q))), CELL);
	float ground = land_y(h.xz);
	bool sea = ground < g_sky.w;
	float y = sea ? water_y(h.xz) : ground;
	vec3 at = vec3(h.x, y + 0.03, h.z);
	v_ring = sea || (id & 1) == 0 ? 1.0 : 0.0;
	float d = distance(at, g_eye);
	v_a = h.y * is_out(hash12(vec2(i, 9.0))) * smoothstep(1.0, 0.0, v_t) * smoothstep(14.0, 5.0, d);
	vec3 o;
	if (v_ring > 0.5) o = vec3(UV.x, 0.0, UV.y) * (0.03 + 0.13 * sqrt(v_t)) * (sea ? 1.4 : 0.7);
	else o = (INV_VIEW_MATRIX[0].xyz * UV.x + vec3(0.0, 1.0, 0.0) * (UV.y + 1.0) * 0.8) * 0.055;
	v_pos = at + (v_a > 0.01 ? o : vec3(0.0));
	VERTEX = v_pos;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float r = length(UV);
	float a;
	if (v_ring > 0.5) a = smoothstep(0.16, 0.0, abs(r - 0.82)) * 0.7;
	else {
		float x = abs(UV.x), y = UV.y * 0.5 + 0.5;
		float top = 4.0 * v_t * (1.0 - v_t);
		a = smoothstep(0.22, 0.0, abs(x - 0.25 - y * 0.55)) * smoothstep(top, top - 0.4, y) * 0.8;
	}
	vec3 light = sky_light(vec3(0.0, 1.0, 0.0)) * 1.3 + g_sun_col / PI * 0.25;
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	ALBEDO = mix(vec3(0.80, 0.85, 0.87) * light, air.rgb, air.a);
	ALPHA = sat(a * v_a);
}
