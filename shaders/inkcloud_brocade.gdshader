// The edge of the painting: silk brocade, faded gold, grey-blue and tea brown, seen flat through a great deal of mist.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never, blend_mix;
#include "lib/air.gdshaderinc"
uniform float u_low = -40.0;
uniform float u_high = 420.0;
uniform float u_level = 1.0;
varying vec3 v_pos;

const vec3 GOLD = vec3(0.50, 0.37, 0.17);
const vec3 BLUE = vec3(0.15, 0.21, 0.25);
const vec3 TEA = vec3(0.20, 0.135, 0.085);
const float EYE = 27.0;          // metres from one flower to the next
const float ROUND = 3780.0;      // 140 of them close the circle: everything along it has to come round, or there is a cut in the north

void vertex() { v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float edge(float d, float w) { return 1.0 - smoothstep(w - fwidth(d), w + fwidth(d), abs(d)); }

// rings that link through each other, a four-petalled flower in every eye
vec3 silk(vec2 p) {
	vec2 q = p / EYE;
	vec2 a = fract(q) - 0.5;
	vec2 b = fract(q + 0.5) - 0.5;
	float r1 = length(a), r2 = length(b);
	vec3 c = mix(BLUE, TEA, smoothstep(0.35, 0.65, textureLod(g_noise, p * 8.0 / ROUND, 0.0).r));
	float links = max(edge(r1 - 0.46, 0.022), edge(r2 - 0.46, 0.022));
	links = max(links, max(edge(r1 - 0.40, 0.009), edge(r2 - 0.40, 0.009)));
	float t = atan(a.y, a.x), u = atan(b.y, b.x);
	float flower = edge(r1 - 0.13 - 0.07 * abs(cos(2.0 * t)), 0.012) + smoothstep(0.055, 0.045, r1);
	flower += edge(r2 - 0.11 - 0.09 * abs(sin(2.0 * u)), 0.012) + smoothstep(0.05, 0.04, r2);
	c = mix(c, GOLD, sat(links + flower) * 0.8);
	float thread = 0.5 + 0.5 * sin(p.x * 6.2831853 * 2406.0 / ROUND) * sin(p.y * 4.0);
	return c * mix(1.0, 0.78 + 0.4 * thread, smoothstep(0.5, 0.1, fwidth(p.x)));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 p = vec2(atan(v_pos.x, v_pos.z) * ROUND / 6.2831853, v_pos.y);
	vec3 c = silk(p);
	// the painting is set in by a plain strip and two gold threads, below and above
	float rim = min(p.y - u_low - 40.0, u_high - p.y);
	c = mix(vec3(0.42, 0.39, 0.32), c, smoothstep(20.0, 21.0, rim));
	c = mix(c, GOLD, max(edge(rim - 20.0, 1.4), edge(rim - 14.0, 0.5)));
	c *= 0.80 + 0.4 * textureLod(g_noise, p * 15.0 / ROUND, 0.0).g;
	c *= (g_amb_side + g_sun_col * 0.12) * 0.8 * u_level;
	float d = distance(eye, v_pos);
	vec4 haze = haze_at(eye, v_pos, 0.0);
	// from afar only a breath of it is left, and its upper border must not cut the sky with a line
	float hem = mix(3.0, 130.0, smoothstep(250.0, 620.0, d));
	float seen = mix(0.85, 0.13, smoothstep(90.0, 620.0, d)) * smoothstep(0.0, 70.0, v_pos.y) * (1.0 - smoothstep(u_high - hem, u_high, v_pos.y));
	ALBEDO = mix(c, haze.rgb, 0.35 * haze.a);
	ALPHA = seen;
}
