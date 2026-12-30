// The wax of the candle that measures the time. u_left: how much of it is left; the light of the flame sinks into the top.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
uniform float u_left = 1.0;
uniform float u_lit = 1.0;
uniform float u_tall = 5.0;
varying vec3 v_pos;
varying float v_up;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float y = VERTEX.y - base.y;
	v_up = y / u_tall;
	VERTEX.y = base.y + min(y, 0.35) + max(y - 0.35, 0.0) * mix(0.10, 1.0, u_left);
	v_pos = VERTEX;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float run = texture(g_noise, vec2(atan(v_pos.x, v_pos.z) * 0.8, v_pos.y * 0.10)).r;
	vec3 c = mix(vec3(0.72, 0.62, 0.46), vec3(0.86, 0.79, 0.64), run);
	ALBEDO = hushed(c, v_pos.xz);
	ROUGHNESS = 0.42;
	SPECULAR = 0.4;
	v_irr = sky_light(n);
	v_rad = sky_light(n) * PI * 0.5;
	EMISSION = vec3(1.0, 0.46, 0.13) * u_lit * (0.75 * exp(-(1.0 - v_up) * u_tall * mix(0.10, 1.0, u_left) * 0.8) + 0.05) + c * wave_glow(v_pos);
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = far_sun(v_pos);
	v_trans = 0.6;
	BASK
}
WBW_LIGHT
