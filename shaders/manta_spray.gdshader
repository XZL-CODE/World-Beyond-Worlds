// Sand in the air: torn puffs that thin out, and grains drawn long by their speed. They glow from below in the moment it leaps out.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
#include "lib/land.gdshaderinc"
uniform float u_drop = 0.0;      // 0 puff, 1 grain
uniform float u_thick = 0.8;
uniform float u_warm = 0.0;      // light of its own
varying vec3 v_pos;
varying flat float v_seed;
varying flat float v_age;

void vertex() {
	v_seed = hash12(vec2(float(INSTANCE_ID) * 1.37, 7.1));
	v_age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 q = UV - 0.5;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 p;
	if (u_drop > 0.5) {
		vec3 along = normalize(MODEL_MATRIX[1].xyz);
		vec3 side = normalize(cross(along, normalize(CAMERA_POSITION_WORLD - at)) + vec3(1e-4));
		p = (side * q.x + along * q.y * 4.5) * size;
	} else {
		float w = v_seed * TAU + v_age * (v_seed - 0.5) * 1.6;
		q = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * q;
		p = (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * size;
	}
	VERTEX = at + p;
	v_pos = VERTEX;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float n = texture(g_noise, UV * 0.42 + v_seed * 7.0).r;
	float m = texture(g_noise, UV * 1.6 + v_seed * 3.0).g;
	float a;
	if (u_drop > 0.5) a = smoothstep(1.0, 0.2, abs(q.x) / max(0.1, 1.0 - abs(q.y))) * smoothstep(1.0, 0.6, abs(q.y));
	else a = smoothstep(v_age * 0.55, v_age * 0.55 + 0.34, (n * 0.62 + m * 0.38) * 1.25 - r * r * 0.72 + 0.12) * smoothstep(1.0, 0.75, r);
	a = sat(a * COLOR.a * u_thick * smoothstep(1.5, 5.0, distance(CAMERA_POSITION_WORLD, v_pos))) * smoothstep(-0.2, 0.7, v_pos.y - land_y(v_pos.xz));
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float back = pow(sat(dot(rd, g_sun_dir)), 4.0);
	vec3 sand = mix(g_sand_a, g_sand_b, 0.35 + 0.65 * m) * vec3(1.10, 1.08, 1.06);
	vec3 lit = sand * (sky_light(vec3(0.0, 0.8 - q.y * 0.2, 0.0)) + g_sun_col * far_sun(v_pos) / PI * (0.40 + 0.35 * (m - 0.3) - 0.12 * q.y + 0.9 * back));
	lit += vec3(1.0, 0.66, 0.30) * u_warm * (0.35 + m) * (1.0 - v_age) * (1.0 - v_age);
	ALBEDO = mix(lit, air.rgb, air.a) * a;
	ALPHA = a;
	PREMUL_ALPHA_FACTOR = 1.0;
}
