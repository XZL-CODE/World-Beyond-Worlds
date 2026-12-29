// One short dab of ink on the back of a stone in the air: pressed down where the way comes from, dry where it goes on.
// Light runs out from the feet that come down on it, the colours stay in it, and the next one calls with a soft rim.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
#include "lib/air.gdshaderinc"

instance uniform vec3 i_size = vec3(2.5, 2.9, 0.0);              // half across, half along, seed
instance uniform vec4 i_step = vec4(0.0, 0.0, 100.0, 0.0);       // where the feet came down, seconds since, 1: has been stepped on
instance uniform float i_call = 0.0;
varying vec2 v_q;         // -1..1 across and along
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_q = VERTEX.xz;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 m = v_q * i_size.xy;
	float seed = i_size.z * 7.3;
	vec2 hair = vec2(m.x * 0.13 + seed, m.y * 0.017);
	float run = texture(g_noise, hair).r * 0.6 + texture(g_noise, hair * vec2(3.1, 2.3) + 0.37).g * 0.4;
	float grain = texture(g_noise, m * 0.19 + seed).b;
	float fine = texture(g_noise, vec2(m.x * 0.61 + seed, m.y * 0.024 + 0.2)).r * 0.65 + texture(g_noise, vec2(m.x * 1.7, m.y * 0.05) + seed).g * 0.35;
	vec2 q = abs(v_q);
	// between a disc and a square, with an edge that wavers; the end that points onwards (-z) is frayed by the hairs
	float r = pow(max(q.x * q.x * q.x + q.y * q.y * q.y, 0.0), 0.3333);
	float onwards = smoothstep(0.1, 1.0, -v_q.y);
	float edge = 0.99 - 0.16 * (texture(g_noise, normalize(v_q + 1e-4) * 0.09 + seed).r) - 0.42 * onwards * smoothstep(0.62, 0.34, run);
	if (r > edge) discard;
	float dry = 0.30 + 0.60 * onwards;
	if (fine < 0.28 + 0.24 * onwards * onwards * smoothstep(0.2, 0.9, r)) discard;      // where the hairs left the paper
	if (run + 0.45 * (1.0 - r) + 0.22 * grain < 0.34 + 0.24 * dry * smoothstep(0.35, 0.95, r)) discard;

	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(v_pos - eye);
	vec3 n = normalize(normalize(v_n) + (texture(g_noise, vec2(m.x * 0.35, m.y * 0.05) + seed).rgb - 0.5) * vec3(0.4, 0.0, 0.4));
	float day = luma(sky_light(vec3(0.0, 1.0, 0.0))) * PI;
	float rim = smoothstep(0.30, 0.02, edge - r);
	vec3 ink = mix(vec3(0.016, 0.018, 0.023), vec3(0.105, 0.108, 0.118), clamp(dry * run + 1.6 * dry * (0.56 - fine) + 0.20 * grain * onwards, 0.0, 1.0));
	ink *= 1.0 - 0.45 * rim;
	// whoever has been here has left the blue and green of a painted mountain
	vec3 stone = mix(vec3(0.030, 0.120, 0.100), vec3(0.032, 0.078, 0.150), smoothstep(0.40, 0.62, 0.5 * run + 0.5 * fine));
	float wash = smoothstep(0.0, 1.2, i_step.z * 1.2 - 0.25 * distance(m, i_step.xy));
	ink = mix(ink, stone, i_step.w * wash * smoothstep(0.45, 1.05, r + 0.9 * (fine - 0.5)) * 0.8);
	vec3 c = ink * (0.35 + day);
	vec3 back = reflect(look, n);
	float gleam = pow(1.0 - clamp(-dot(look, n), 0.0, 1.0), 3.0);
	c += sky_light(vec3(back.x, abs(back.y), back.z)) * PI * (0.03 + 0.30 * gleam) * 0.35;

	// the ring that runs out from the feet, and the warmth that stays a moment
	float t = i_step.z;
	float off = (distance(m, i_step.xy) - t * 5.0) / 0.42;
	float ring = exp(-off * off) * smoothstep(1.3, 0.1, t);
	float warm = exp(-t * 1.1) * (0.25 + 0.75 * rim);
	float calls = i_call * (0.55 + 0.45 * sin(TIME * 2.6)) * (0.12 + 0.88 * rim);
	vec3 gold = vec3(1.0, 0.80, 0.46) * (0.35 + 0.65 * day);
	c += gold * (0.95 * ring + 0.38 * warm + 0.70 * calls);
	vec4 air = haze_at(eye, v_pos, 0.0);
	ALBEDO = mix(c, air.rgb, air.a);
}
