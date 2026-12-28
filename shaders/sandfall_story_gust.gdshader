// A gust as a wall of sand coming down the wind. Three sheets, one behind the other: VERTEX.y holds the sheet, UV the place on it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "lib/air.gdshaderinc"
#include "lib/land.gdshaderinc"
uniform float u_life = 0.0;
uniform float u_high = 27.0;
uniform vec3 u_sand : source_color = vec3(0.86, 0.66, 0.47);
varying vec3 v_pos;
varying float v_sheet;
varying float v_up;
varying float v_x;

void vertex() {
	v_sheet = floor((VERTEX.y + 1.0) * 0.5);
	v_up = 1.0 - UV.y;
	v_x = VERTEX.x;
	float lift = v_up * v_up * 0.4 + v_up * 0.6;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, 0.0, 1.0)).xyz;
	vec3 ahead = normalize(MODEL_MATRIX[2].xyz);
	float wob = textureLod(g_noise, vec2(VERTEX.x * 0.008 + v_sheet * 0.37, TIME * 0.05), 0.0).r - 0.5;
	// it bulges forward at the foot and leans back above, and it is a bow, not a ruler
	p += ahead * (wob * 16.0 + v_sheet * 5.0 - 5.0 - VERTEX.x * VERTEX.x * 0.0016 + 7.0 * sin(v_up * 2.6) * (0.6 + wob));
	float top = u_high * (0.72 + 0.75 * textureLod(g_noise, vec2(VERTEX.x * 0.013 + TIME * 0.06, 0.3 * v_sheet), 0.0).g);
	p.y = land_y(p.xz) - 1.5 + lift * top * (0.35 + 0.65 * u_life);
	v_pos = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	float s = v_sheet;
	float up = v_up;
	vec2 q = vec2(v_x * 0.016 + s * 0.31, up * 0.42);
	vec2 bend = vec2(texture(g_noise, q * 0.7 + vec2(0.0, -TIME * 0.05)).r, texture(g_noise, q * 0.7 + vec2(0.4, -TIME * 0.06)).g) - 0.5;
	float big = texture(g_noise, q + bend * 0.35 + vec2(TIME * 0.02, -TIME * 0.11)).r;
	float mid = texture(g_noise, q * 2.7 + bend * 0.5 + vec2(-TIME * 0.05, -TIME * 0.27)).g;
	float fine = texture(g_noise, q * 9.0 + vec2(TIME * 0.12, -TIME * 0.7)).r;
	float body = big * 0.55 + mid * 0.32 + fine * 0.13;
	float edge = 0.22 + 0.62 * up * up;
	float a = smoothstep(edge, edge + 0.24, body + 0.16 * (1.0 - up));
	a *= smoothstep(0.0, 0.05, up) * smoothstep(1.0, 0.72, up);
	a *= smoothstep(115.0, 70.0, abs(v_x));
	float d = distance(CAMERA_POSITION_WORLD, v_pos);
	a *= smoothstep(1.0, 9.0, d) * u_life * (s < 0.5 ? 0.95 : 0.7);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float shape = sat((body - 0.36) * 2.6);                  // billows: lit crowns, violet hollows
	float through = pow(sat(dot(rd, g_sun_dir)), 4.0);
	vec3 light = sky_light(vec3(0.0, 0.8, 0.0) - rd * 0.6) * (0.62 + 0.5 * shape) + g_sun_col / PI * (0.16 + 0.62 * shape + through * 0.9 * (1.0 - a * 0.5));
	ALBEDO = u_sand * light * (0.82 + 0.25 * up);
	ALPHA = a;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
