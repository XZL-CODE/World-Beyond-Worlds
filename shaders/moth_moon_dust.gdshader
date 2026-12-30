// Silver dust that stays in the air behind the moon moth, and the snow that rises with it.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
uniform float u_snow = 0.0;      // 0 dust that glitters, 1 flakes
varying vec3 v_pos;
varying flat vec2 v_own;
varying flat float v_lit;

void vertex() {
	v_own = hash22(vec2(float(INSTANCE_ID) * 1.37, 7.1));
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(CAMERA_POSITION_WORLD, at);
	// each grain turns, and only now and then shows its bright side
	float turn = pow(max(0.5 + 0.5 * sin(TIME * (1.2 + 2.6 * v_own.x) + v_own.y * 40.0), 0.0), 9.0);
	v_lit = mix(0.16 + 1.9 * turn, 0.75, u_snow);
	float size = length(MODEL_MATRIX[0].xyz) * mix(0.75 + 0.8 * turn, 1.0, u_snow);
	// never smaller than a pixel or so: fainter instead
	float least = d * 0.0016;
	v_lit *= min(1.0, pow(max(size / least, 0.0), 1.4));
	size = max(size, least);
	vec2 q = UV - 0.5;
	VERTEX = at + (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * size * 2.0;
	v_pos = VERTEX;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float toward = 0.35 + 1.6 * pow(sat(dot(rd, g_sun_dir)), 3.0);
	vec3 up = sky_light(vec3(0.0, 1.0, 0.0));
	float near = smoothstep(0.6, 2.2, distance(CAMERA_POSITION_WORLD, v_pos));
	if (u_snow > 0.5) {
		float a = smoothstep(1.0, 0.45, r) * COLOR.a * 0.85 * near * min(v_lit, 1.0);
		vec3 lit = vec3(0.80, 0.85, 0.92) * (up + g_sun_col / PI * 0.6);
		ALBEDO = mix(lit, air.rgb, air.a) * a;
		ALPHA = a;
	} else {
		float a = (exp(-r * r * 11.0) + 0.16 * pow(max(1.0 - r, 0.0), 2.0)) * COLOR.a * v_lit * near;
		vec3 tint = mix(vec3(0.78, 0.90, 1.0), vec3(1.0, 0.86, 0.58), step(0.80, v_own.x));
		ALBEDO = tint * (luma(up) * 3.4 + luma(g_sun_col) * toward * 0.9) * a * (1.0 - air.a);
		ALPHA = a * 0.12;
	}
	PREMUL_ALPHA_FACTOR = 1.0;
}
