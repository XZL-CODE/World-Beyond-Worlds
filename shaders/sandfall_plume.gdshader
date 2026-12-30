// Sand smoking off a dune's crest. One ribbon a crest point, +x down the wind, turned about it to face the eye.
// UV: x 0..1 along, y 0..1 up.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords, shadows_disabled;
#include "lib/air.gdshaderinc"
uniform vec3 u_sand : source_color = vec3(0.95, 0.84, 0.70);
varying vec3 v_pos;
varying float v_seed;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 along = MODEL_MATRIX[0].xyz;
	float size = length(along);
	along /= size;
	vec3 to = CAMERA_POSITION_WORLD - at;
	vec3 rise = normalize(cross(along, normalize(to)));
	rise *= sign(rise.y + 1e-4);
	v_seed = fract(at.x * 0.137 + at.z * 0.071);
	float x = UV.x;
	float wide = size * (0.5 + 1.7 * x);
	v_pos = at + along * x * size * 11.0 + rise * (UV.y - 0.28) * wide + vec3(0.0, size * (0.25 + 0.9 * x * (1.0 - 0.7 * x)), 0.0);
	VERTEX = v_pos;
	NORMAL = normalize(to);
}

void fragment() {
	float d = distance(CAMERA_POSITION_WORLD, v_pos);
	float speed = 0.5 + 0.8 * g_weather.x;
	float n1 = texture(g_noise, vec2(UV.x * 0.42 - TIME * 0.21 * speed + v_seed * 5.0, UV.y * 0.32 + v_seed)).r;
	float n2 = texture(g_noise, vec2(UV.x * 1.1 - TIME * 0.62 * speed + v_seed, UV.y * 0.9)).g;
	float gust = smoothstep(0.40, 0.62, texture(g_noise, v_pos.xz * 0.006 - TIME * vec2(0.045, 0.011) * speed).g);
	float y = UV.y * 2.0 - 1.0;
	float a = smoothstep(0.38, 0.85, n1 * 0.6 + n2 * 0.4 + 0.12 * (1.0 - UV.x)) * (1.0 - y * y) * smoothstep(0.0, 0.05, UV.x) * pow(max(1.0 - UV.x, 0.0), 1.4);
	ALPHA = a * (0.25 + 0.75 * gust) * 0.75 * smoothstep(0.08, 0.6, g_weather.x) * smoothstep(2.0, 9.0, d);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float through = pow(sat(dot(rd, g_sun_dir)), 4.0);
	ALBEDO = u_sand * (sky_light(vec3(0.0, 1.0, 0.0)) + g_sun_col / PI * (0.55 + through * 1.3));
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
