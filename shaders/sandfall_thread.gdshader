// The thread of sand that falls out of the middle of the sky. A ribbon that always turns to the eye, shaded as if it were round.
// UV: x -1..1 across, y 0 at its foot, 1 where it leaves the sky.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords, shadows_disabled;
#include "lib/air.gdshaderinc"
uniform float u_high = 620.0;
uniform float u_wide = 2.0;                              // half width of the dense middle
uniform vec3 u_sand : source_color = vec3(0.93, 0.80, 0.64);
uniform float u_own = 0.0;                                // light of its own
varying vec3 v_pos;
varying float v_half;
varying float v_far;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float up = UV.y * UV.y * u_high;                      // more rows near the foot, where it frays
	vec3 at = foot + vec3(0.0, up, 0.0);
	float t = TIME * 0.23;
	at.xz += vec2(sin(up * 0.011 + t), cos(up * 0.009 + t * 1.3)) * 1.3 * smoothstep(0.0, 220.0, up) * (0.4 + g_weather.x);
	vec3 to = CAMERA_POSITION_WORLD - at;
	v_far = length(to);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + 1e-5);
	v_half = u_wide * 3.4 * (1.0 + 0.9 * exp(-up / 9.0)) + v_far * 0.0035;
	v_pos = at + side * UV.x * v_half;
	VERTEX = v_pos;
	NORMAL = normalize(vec3(to.x, 0.0, to.z) + 1e-5);
}

void fragment() {
	float up = v_pos.y - NODE_POSITION_WORLD.y;
	float x = UV.x * v_half;
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float turn = atan(rd.x, rd.z) * 3.0;
	float wide = u_wide + v_far * 0.0014;
	float round_ = clamp(x / wide, -1.0, 1.0);
	float skin = asin(round_ * 0.98) * 0.32 + turn;
	// strands and clots, falling fast; the fine ones only close by
	float a = texture(g_noise, vec2(skin * 0.9, up * 0.0042 + TIME * 0.105)).r;
	float b = texture(g_noise, vec2(skin * 2.3 + 0.4, up * 0.0131 + TIME * 0.36)).g;
	float c = texture(g_noise, vec2(skin * 7.0, up * 0.041 + TIME * 1.15)).r;
	float strand = mix(a * 0.55 + b * 0.45, a * 0.35 + b * 0.35 + c * 0.30, smoothstep(160.0, 30.0, v_far));
	float mid = exp(-pow(abs(x / wide), 2.0) * 1.35);
	float veil = exp(-pow(abs(x / (wide * 2.1)), 2.0) * 1.2) * (1.0 - UV.x * UV.x);
	float thick = mid * (0.62 + 1.25 * smoothstep(0.30, 0.75, strand)) + veil * 0.34 * smoothstep(0.35, 0.8, a * 0.5 + c * 0.5);
	thick *= smoothstep(1.0, 0.66, UV.y);
	float alpha = 1.0 - exp(-thick * 1.9);
	// a round thing of loose grains: a bright side, a violet side, light coming through against the sun
	vec3 to = normalize(vec3(-rd.x, 0.0, -rd.z) + 1e-5);
	vec3 side = vec3(to.z, 0.0, -to.x);
	vec3 n = normalize(side * round_ + to * sqrt(max(1.0 - round_ * round_, 0.02)));
	float lit = sat(dot(n, g_sun_dir) * 0.6 + 0.4);
	float through = pow(sat(dot(rd, g_sun_dir)), 5.0) * (1.6 - 0.8 * mid);
	vec3 light = sky_light(n) * 1.05 + g_sun_col / PI * (lit * 1.05 + through * 1.4);
	vec3 col = u_sand * light * (0.72 + 0.62 * strand) + u_sand * u_own * (0.5 + strand);
	ALBEDO = col + wave_glow(v_pos) * 0.4;
	// whoever stands under it is in a rain of sand, not before a painted card
	vec3 off = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
	ALPHA = sat(alpha) * 0.97 * smoothstep(2.0, 8.0, length(off.xz)) * smoothstep(1.0, 7.0, v_far);
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0) * vec4(1.0, 1.0, 1.0, 0.72);
}
