// The songbird that leads the way: the model of props/songbird, wings folded while it sits, beating while it flies.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "life.gdshaderinc"
uniform float u_fly = 0.0;
uniform float u_beat = 9.0;

void vertex() {
	vec3 v = (inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	vec3 n = NORMAL;
	float side = v.x < 0.0 ? -1.0 : 1.0;
	float part = floor(CUSTOM0.w * 4.0 + 0.5);
	float far = CUSTOM0.x;
	v_aux = CUSTOM0;
	v_c = COLOR.rgb * COLOR.rgb * u_tint.rgb;
	if (part == 1.0) {
		vec3 shut = vec3(side * (0.021 + 0.004 * far), 0.012 - 0.010 * far, v.z * 0.62 + 0.006 + 0.062 * far);
		float ph = g_time * TAU * u_beat;
		beat(v, n, side, far, 0.15 + 0.9 * sin(ph), 0.95 * sin(ph - 0.8));
		v = mix(shut, v, u_fly);
	}
	v_pos = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	v_n = n;
	VERTEX = v_pos;
	NORMAL = n;
}

void fragment() {
	vec3 c = v_c;
	LIFE_FRAGMENT(0.8, v_aux.y * 0.8 + 0.15)
	BASK
}
WBW_LIGHT
