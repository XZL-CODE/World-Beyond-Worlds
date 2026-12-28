// Steam over the hot springs: tall soft sheets that always face the eye and dissolve as they rise.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never, ambient_light_disabled;
#include "lib/air.gdshaderinc"
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 v_pos;
varying flat float v_seed;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	v_seed = fract(at.x * 0.37 + at.z * 0.61);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - at));
	float up = 1.0 - UV.y;
	vec3 lean = vec3(0.55, 0.0, 0.25) * up * up * size.y * (0.15 + 0.5 * g_weather.x);
	v_pos = at + side * VERTEX.x * size.x * (0.65 + 0.6 * up) + vec3(0.0, up * size.y, 0.0) + lean;
	VERTEX = (VIEW_MATRIX * vec4(v_pos, 1.0)).xyz;
}

void fragment() {
	vec2 q = vec2(UV.x, 1.0 - UV.y);
	float t = TIME * 0.05;
	float a = texture(g_noise, vec2(q.x * 0.33 + v_seed, q.y * 0.42 + v_seed * 3.0 - t * 1.6)).r;
	float b = texture(g_noise, vec2(q.x * 0.8 - v_seed, q.y * 0.9 - t * 3.1 + a * 0.25)).g;
	float puff = smoothstep(0.34, 0.95, a * 0.62 + b * 0.46);
	float shape = smoothstep(0.0, 0.28, q.x) * smoothstep(1.0, 0.72, q.x) * smoothstep(0.0, 0.12, q.y) * pow(max(1.0 - q.y, 0.0), 1.3);
	vec4 far = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(u_depth, SCREEN_UV, 0.0).r, 1.0);
	float gap = VERTEX.z - far.z / far.w;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	float back = pow(sat(dot(rd, g_sun_dir) * 0.5 + 0.5), 4.0);
	vec4 air = haze_at(eye, v_pos, 0.0);
	vec3 c = (g_amb_up * 0.42 + g_sun_col * far_sun(v_pos) * (0.16 + 0.55 * back)) * vec3(0.92, 0.97, 1.0);
	ALBEDO = mix(c, air.rgb, air.a);
	ALPHA = shape * puff * 0.62 * smoothstep(0.0, 1.2, gap) * smoothstep(1.0, 4.0, d) * (1.0 - air.a * 0.8);
}
