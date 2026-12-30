// A shade: ink let fall into water, that has learnt to look back. A cloud marched inside a box; the box is only its frame.
// Its space has the feet at the origin and the face towards -z; it is about 1.1 m tall.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_time;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
instance uniform vec4 i_eyes = vec4(0.7, 0.0, 0.0, 0.0);   // how open, how alarmed, pupils right, pupils up
instance uniform vec4 i_body = vec4(0.0);                  // coming apart 0..1, hurt 0..1, phase, gathered 0..1
instance uniform vec3 i_flow = vec3(0.0);                  // its own speed, in its own space
const vec3 HALF = vec3(1.05, 0.98, 1.05);
const vec3 MID = vec3(0.0, 0.88, 0.0);
varying vec3 v_from;
varying vec3 v_to;
varying mat4 v_inv;

void vertex() {
	v_inv = inverse(MODEL_MATRIX);
	v_from = (v_inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz + MID;
	v_to = VERTEX + MID;
}

float ink(vec2 p) { return textureLod(g_noise, p, 0.0).r; }

// distance to the soft skin of the body, before the ink starts to run
float body(vec3 q, float t, out float torn) {
	float low = clamp((0.86 - q.y) / 0.86, 0.0, 1.2);
	float slow = low * low;
	q.xz += i_flow.xz * slow * 0.13 + vec2(sin(t * 0.9 + q.y * 3.6), cos(t * 0.7 + q.y * 3.0)) * 0.07 * low;
	float a = atan(q.z, q.x) / (2.0 * PI);
	float r = length(q.xz);
	float run = textureLod(g_noise, vec2(a * 2.0 + 0.1, q.y * 0.10 + t * 0.030), 0.0).g;
	float fine = textureLod(g_noise, vec2(a * 3.0 + 0.3, q.y * 0.34 + t * 0.075), 0.0).r;
	float lump = ink(vec2(a + t * 0.011, q.y * 0.25 - t * 0.035));
	torn = fine;
	// a bowed head that draws up into a wisp, on sloping shoulders that hang down like wet cloth and run out in drips
	float tip = max(q.y - 0.86, 0.0);
	vec3 h = q - vec3(0.05 * sin(t * 0.8) * tip * 4.0, 0.82, -0.03 + tip * 0.5);
	h.y *= h.y > 0.0 ? 0.80 : 1.0;
	float head = length(h) - 0.225 + tip * 0.10;
	float skirt = r - mix(0.15, 0.33, smoothstep(0.05, 0.85, low));
	skirt = max(skirt, q.y - 0.78);
	skirt += smoothstep(0.35, 1.0, low) * smoothstep(0.30, 0.68, run) * 0.34;
	skirt += smoothstep(0.12, 0.0, q.y) * 0.05;
	float k = 0.17;
	float m = clamp(0.5 + 0.5 * (skirt - head) / k, 0.0, 1.0);
	float d = mix(skirt, head, m) - k * m * (1.0 - m);
	d += (lump - 0.5) * 0.09 + (fine - 0.45) * 0.10 * smoothstep(0.1, 0.7, low);
	return d + i_body.x * (0.06 + fine * 0.55);
}

float cloud(vec3 q, float t, out float d) {
	float torn;
	d = body(q, t, torn);
	float dense = smoothstep(0.03, -0.07, d) * 42.0;
	// a thin wash bleeds out round it, in curls that rise
	vec2 c = vec2(q.x * 0.36 + q.z * 0.23, q.y * 0.30 - t * 0.045);
	vec2 bend = vec2(ink(c * 0.7 + 0.4), ink(c * 0.8 + 0.7)) - 0.5;
	float curl = textureLod(g_noise, c + bend * 0.45 + q.zx * 0.15, 0.0).g;
	float thread = smoothstep(0.10, 0.0, abs(curl - 0.48)) + 0.35 * smoothstep(0.45, 0.8, curl);
	float room = smoothstep(0.30, 0.0, d) * smoothstep(1.70, 1.0, q.y) * smoothstep(-0.02, 0.10, q.y);
	dense += thread * room * room * (3.2 + 3.0 * i_body.x);
	return dense * (1.0 - smoothstep(0.55, 1.0, i_body.x));
}

vec2 box(vec3 o, vec3 d) {
	vec3 a = (MID - HALF - o) / d;
	vec3 b = (MID + HALF - o) / d;
	vec3 n = min(a, b), f = max(a, b);
	return vec2(max(max(n.x, n.y), max(n.z, 0.0)), min(f.x, min(f.y, f.z)));
}

// one eye: pale, with a dim middle that looks at you, under a lid that droops to the outside
vec4 eye(vec3 o, vec3 d, float side, out float at) {
	vec3 c = vec3(side * 0.088, 0.83 - 0.05 * i_body.w, -0.235);
	float r = 0.044 + 0.018 * i_eyes.y;
	at = dot(c - o, d);
	vec3 h = (o + d * at - c) / r;
	float far = length(h);
	float disc = smoothstep(1.0, 0.82, far);
	float lid = mix(-1.15, 1.25, i_eyes.x) - h.x * side * 0.42 * (1.0 - i_eyes.y);
	disc *= smoothstep(0.16, -0.16, h.y - lid);
	float dim = smoothstep(0.52, 0.18, length(h.xy - vec2(i_eyes.z, i_eyes.w) * 0.42)) * mix(0.72, 0.9, i_eyes.y);
	float front = smoothstep(0.15, 0.55, d.z);
	vec3 pale = vec3(0.80, 0.86, 0.90) * (1.0 - dim * 0.9);
	return vec4(pale, disc * front);
}

void fragment() {
	vec3 o = v_from;
	vec3 d = normalize(v_to - v_from);
	float t = g_time + i_body.z * 37.0;
	vec2 span = box(o, d);
	float depth = textureLod(u_depth, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 hit_world = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 hit = (v_inv * vec4(hit_world, 1.0)).xyz + MID;
	float wall = dot(hit - o, d);
	float end = min(span.y, wall);
	if (end <= span.x) discard;

	vec3 sky = sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 smoke = mix(sky, vec3(luma(sky)), 0.35) * vec3(0.30, 0.33, 0.40) + vec3(0.010, 0.013, 0.021);
	vec3 deep = sky * vec3(0.006, 0.007, 0.011);
	vec3 burn = vec3(1.7, 0.95, 0.40) * i_body.y;

	float at_a, at_b;
	vec4 ea = eye(o, d, -1.0, at_a);
	vec4 eb = eye(o, d, 1.0, at_b);
	bool see_a = ea.a > 0.001, see_b = eb.a > 0.001;

	float x = span.x + 0.035 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float through = 1.0;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 40; i++) {
		if (x > end || through < 0.02) break;
		vec3 q = o + d * x;
		float far;
		float n = cloud(q, t, far);
		// the ink thins in front of the eyes
		float open = min(length((q - vec3(-0.088, 0.83, -0.29)) * vec3(1.0, 1.0, 0.55)), length((q - vec3(0.088, 0.83, -0.29)) * vec3(1.0, 1.0, 0.55)));
		n *= smoothstep(0.04, 0.078, open) * 0.98 + 0.02;
		float s = max(0.028, far * 0.55);
		float take = 1.0 - exp(-n * s);
		if (see_a && x + s > at_a) { c += through * ea.a * ea.rgb * (sky * 0.55 + 0.34); through *= 1.0 - ea.a; see_a = false; }
		if (see_b && x + s > at_b) { c += through * eb.a * eb.rgb * (sky * 0.55 + 0.34); through *= 1.0 - eb.a; see_b = false; }
		vec3 here = mix(smoke, deep, smoothstep(0.3, 9.0, n));
		here += burn * smoothstep(-0.10, 0.03, far) * smoothstep(0.2, 2.0, n);
		c += through * take * here;
		through *= 1.0 - take;
		x += s;
	}
	float a = 1.0 - through;
	c = a > 0.001 ? c / a : c;

	// its shadow, soft and close
	if (wall < span.y + 0.6 && abs(hit.y) < 0.55) {
		float k = smoothstep(0.62, 0.05, length(hit.xz)) * 0.55 * (1.0 - i_body.x) * smoothstep(0.55, 0.1, abs(hit.y));
		vec3 dark = sky * 0.01;
		float both = a + k * (1.0 - a);
		c = both > 0.001 ? (c * a + dark * k * (1.0 - a)) / both : c;
		a = both;
	}
	ALBEDO = c;
	ALPHA = a;
	FOG = haze_at(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz, 0.0);
}
