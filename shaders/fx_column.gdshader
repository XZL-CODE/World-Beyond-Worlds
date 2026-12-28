// A thread or pillar that stands in the air: a line of smoke, a rising light. Never thinner than a pixel or two, so it is seen from far.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_lamps;
instance uniform vec4 i_color = vec4(1.0, 0.72, 0.36, 0.0);  // colour, how much it covers: 0 light, 1 smoke
instance uniform vec4 i_shape = vec4(0.5, 30.0, 0.0, 0.3);   // width, height, waver, rising speed
instance uniform float i_on = 1.0;
varying vec3 v_pos;
varying float v_thin;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float y = UV.y;
	float h = y * i_shape.y;
	vec3 p = foot + vec3(0.0, h, 0.0);
	float t = TIME * i_shape.w;
	vec3 to = CAMERA_POSITION_WORLD - p;
	float px = length(to) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	// smoke sways and spreads enough to be seen as smoke from far away, too
	float drift = max(i_shape.z, i_color.a * min(px, 1.6) * 11.0) * y * (0.35 + y);
	p.x += drift * (sin(h * 0.055 - t * 1.6 + foot.x) + 0.35 * sin(h * 0.13 - t * 2.6));
	p.z += drift * (cos(h * 0.045 - t * 1.4 + foot.z) + 0.35 * sin(h * 0.12 - t * 2.3));
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	float natural = i_shape.x * mix(0.55, 1.0 + i_color.a * 3.2, y);
	float w = max(natural, px * mix(3.0 + min(i_shape.x, 2.0), mix(2.6, 10.0, y), i_color.a));
	v_thin = pow(max(natural / w, 0.0), 0.35);
	p += side * (UV.x - 0.5) * w;
	VERTEX = p;
	v_pos = p;
}

void fragment() {
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	air.a *= 0.5;
	float y = UV.y;
	float x = abs(UV.x - 0.5) * 2.0;
	float streak = texture(g_noise, vec2(UV.x * 0.22 + MODEL_MATRIX[3].x, y * i_shape.y * 0.012 - TIME * i_shape.w * 0.12)).r;
	float body = (1.0 - smoothstep(0.0, 1.0, x)) * mix(1.0, sat(streak * 2.4 - 0.4), i_color.a * y);
	float a = i_on * v_thin * mix(body * body, body, i_color.a);
	float ends = smoothstep(0.0, 0.05, y) * pow(max(1.0 - y, 0.0), mix(1.7, 0.9, i_color.a));
	a *= ends * mix(0.55 + 0.9 * streak, 0.55 + 1.2 * streak, i_color.a);
	a = sat(a);
	float near = smoothstep(0.6, 3.0, distance(CAMERA_POSITION_WORLD, v_pos));
	a *= near;
	vec3 smoke = i_color.rgb * (sky_light(vec3(0.0, 1.0, 0.0)) + g_sun_col * 0.12);
	vec3 light = i_color.rgb * mix(1.0, 0.5, g_lamps) * (1.0 - air.a);
	ALBEDO = mix(light, mix(smoke, air.rgb, air.a), i_color.a) * a;
	ALPHA = a * i_color.a;
	PREMUL_ALPHA_FACTOR = 1.0;
}
