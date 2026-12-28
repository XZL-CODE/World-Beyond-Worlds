// What a wing beat blows off the ground: low torn puffs, spray over water and pale dust and mist over land.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 v_pos;
varying flat float v_seed;
varying flat float v_age;

void vertex() {
	v_seed = hash12(vec2(float(INSTANCE_ID) * 1.37, 3.7));
	v_age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 q = (UV - 0.5) * vec2(1.6, 0.8) * size;
	VERTEX = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * q.x + vec3(0.0, 1.0, 0.0) * (q.y + 0.25 * size);
	v_pos = VERTEX;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float n = texture(g_noise, UV * vec2(0.5, 0.25) + v_seed * 7.0 + vec2(v_age * 0.08, 0.0)).r;
	float m = texture(g_noise, UV * vec2(1.7, 0.9) + v_seed * 3.0).g;
	float r = dot(q, q);
	float a = smoothstep(0.30 + v_age * 0.25, 0.80, (n * 0.65 + m * 0.35) * 1.35 - r * 0.62) * smoothstep(1.0, 0.5, r);
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(u_depth, SCREEN_UV, 0.0).r, 1.0);
	float room = VERTEX.z - seen.z / seen.w;
	a = sat(a * COLOR.a * 0.42 * smoothstep(0.0, 1.2, room) * smoothstep(1.5, 6.0, distance(CAMERA_POSITION_WORLD, v_pos)));
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	vec3 lit = vec3(0.72, 0.75, 0.74) * (sky_light(vec3(0.0, 0.8, 0.0)) + g_sun_col * far_sun(v_pos) / PI * (0.40 + 0.3 * m));
	ALBEDO = mix(lit, air.rgb, air.a) * a;
	ALPHA = a;
	PREMUL_ALPHA_FACTOR = 1.0;
}
