// The moon of Clockmoon Ridge is a clock: an ivory dial with twelve marks and two dark hands, old craters under the glaze.
// Drawn on a square that faces the eye. The dial fills the middle third, its halo the rest.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled, depth_draw_never;
#include "lib/air.gdshaderinc"
uniform float u_time = 715.0;       // minutes since twelve: 715 is five to twelve
uniform float u_light = 1.0;        // how brightly it burns
uniform float u_halo = 1.0;
varying vec3 v_dir;

const float DIAL = 0.16;            // radius of the dial in the square

void vertex() {
	v_dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

// a tapering hand from behind the middle out to len; negative inside
float hand(vec2 q, float turn, float len, float wide) {
	vec2 a = vec2(sin(turn), cos(turn));
	float along = dot(q, a);
	float side = abs(dot(q, vec2(a.y, -a.x)));
	float t = sat((along + 0.16) / (len + 0.16));
	float body = side - wide * mix(0.55, 1.0, smoothstep(0.0, 0.55, t)) * smoothstep(1.0, 0.62, t) - 0.004;
	float ring = abs(length(q - a * len * 0.66) - wide * 1.7) - wide * 0.42;
	return min(max(body, max(-0.16 - along, along - len)), ring);
}

void fragment() {
	vec2 q = (UV - 0.5) * vec2(1.0, -1.0) / DIAL;
	float r = length(q);
	float aa = max(fwidth(q.y), 1e-4) * 0.8;
	float inside = smoothstep(aa, -aa, r - 1.0);

	float sea = texture(g_noise, q * 0.11 + 0.31).r * 0.65 + texture(g_noise, q * 0.31).g * 0.35;
	vec3 face = mix(vec3(0.98, 0.92, 0.78), vec3(0.80, 0.77, 0.70), smoothstep(0.44, 0.64, sea));
	float pit = texture(g_noise, q * 0.24 + 0.17).b;
	face *= 1.0 - 0.10 * smoothstep(0.26, 0.10, pit) + 0.05 * smoothstep(0.05, 0.0, abs(pit - 0.28));
	face *= 1.0 - 0.20 * r * r;

	// the rim, the minute track and twelve marks, three of a kind longer
	float turn = atan(q.x, q.y);
	float hour = turn / (2.0 * PI) * 12.0;
	float off = (hour - round(hour)) / 12.0 * 2.0 * PI * r;
	float big = step(0.5, 1.0 - min(1.0, abs(mod(round(hour) + 12.0, 3.0))));
	float mark = max(abs(off) - mix(0.024, 0.044, big), abs(r - mix(0.80, 0.775, big)) - mix(0.055, 0.085, big));
	float minute = turn / (2.0 * PI) * 60.0;
	float dot60 = length(vec2((minute - round(minute)) / 60.0 * 2.0 * PI * r, r - 0.915)) - 0.009;
	float track = min(abs(r - 0.965) - 0.014, dot60);
	float ink = smoothstep(aa, -aa, mark) * 0.80 + smoothstep(aa, -aa, track) * 0.55;
	float hands = min(hand(q, u_time / 720.0 * 2.0 * PI, 0.50, 0.072), hand(q, u_time / 60.0 * 2.0 * PI, 0.78, 0.052));
	hands = min(hands, r - 0.055);
	float shade = smoothstep(0.05, -0.02, min(hand(q + vec2(-0.012, 0.018), u_time / 720.0 * 2.0 * PI, 0.50, 0.072), hand(q + vec2(-0.012, 0.018), u_time / 60.0 * 2.0 * PI, 0.78, 0.052)));
	face *= 1.0 - 0.22 * shade;
	face = mix(face, vec3(0.060, 0.072, 0.105), min(ink, 1.0));
	face = mix(face, vec3(0.022, 0.028, 0.048), smoothstep(aa, -aa, hands));

	vec3 d = normalize(v_dir);
	// on the last flight it reaches below the horizon: no clouds there, and it sinks into the haze
	vec4 cl = mix(clouds(d), vec4(0.0, 0.0, 0.0, 1.0), smoothstep(0.0, -0.015, d.y));
	float halo = (exp(-max(r - 1.0, 0.0) * 5.0) * 0.30 + exp(-max(r - 1.0, 0.0) * 1.5) * 0.11) * smoothstep(3.3, 1.6, r) * u_halo;
	halo *= 0.35 + 0.65 * cl.a + 0.5 * (1.0 - cl.a) * exp(-r);
	vec3 dial = cl.rgb + cl.a * face * u_light;
	vec3 glow = vec3(0.62, 0.72, 0.92) * u_light;
	float out_a = sat(halo);
	ALBEDO = mix(glow, dial, inside);
	ALPHA = max(inside, out_a) * smoothstep(-0.20, 0.0, d.y);
}
