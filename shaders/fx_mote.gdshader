// What short effects are made of, one small card per particle. Glowing ones shine by themselves, the others take the light of the hour.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
float bell(float x) { return exp(-x * x); }
global uniform float g_lamps;
uniform int u_shape = 0;        // 0 dot 1 streak 2 petal 3 leaf 4 flake 5 puff 6 ink 7 feather 8 star 9 ripple 10 drop
uniform float u_glow = 0.0;     // 1 shines, 0 is lit
uniform float u_tumble = 0.0;   // turns a second in the air
varying vec3 v_pos;
varying flat float v_seed;
varying flat float v_age;
varying float v_face;

mat3 turn(vec3 a, float w) {
	float c = cos(w), s = sin(w), k = 1.0 - c;
	return mat3(vec3(a.x * a.x * k + c, a.x * a.y * k + a.z * s, a.x * a.z * k - a.y * s),
		vec3(a.x * a.y * k - a.z * s, a.y * a.y * k + c, a.y * a.z * k + a.x * s),
		vec3(a.x * a.z * k + a.y * s, a.y * a.z * k - a.x * s, a.z * a.z * k + c));
}

void vertex() {
	v_seed = hash12(vec2(float(INSTANCE_ID) * 1.37, 7.1));
	v_age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 q = UV - 0.5;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 n = INV_VIEW_MATRIX[2].xyz;
	vec3 p;
	if (u_shape == 9) {
		p = vec3(q.x, 0.0, q.y) * size * (0.15 + 0.85 * sqrt(v_age));
		n = vec3(0.0, 1.0, 0.0);
	} else if (u_shape == 1 || u_shape == 10) {
		vec3 along = normalize(MODEL_MATRIX[1].xyz);
		vec3 side = normalize(cross(along, normalize(CAMERA_POSITION_WORLD - at)) + vec3(1e-4));
		p = (side * q.x + along * q.y * (u_shape == 1 ? 3.2 : 1.7)) * size;
	} else if (u_tumble > 0.0) {
		vec3 axis = normalize(vec3(hash12(vec2(v_seed, 1.0)), hash12(vec2(v_seed, 2.0)), hash12(vec2(v_seed, 3.0))) - 0.5);
		mat3 m = turn(axis, v_seed * TAU + TIME * u_tumble * TAU * (0.6 + 0.8 * v_seed));
		p = m * vec3(q.x, q.y, 0.0) * size;
		n = m * vec3(0.0, 0.0, 1.0);
	} else {
		float w = v_seed * TAU + v_age * (v_seed - 0.5) * 2.0;
		q = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * q;
		p = (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * size;
	}
	v_face = n.y;
	VERTEX = at + p;
	v_pos = VERTEX;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float a = 0.0;
	vec3 c = COLOR.rgb;
	float noise = texture(g_noise, UV * 0.33 + v_seed * 7.0).r;
	if (u_shape == 0) {
		a = exp(-r * r * 9.0) + 0.25 * pow(max(1.0 - r, 0.0), 2.0);
		c = mix(c, vec3(1.0, 0.95, 0.84), exp(-r * r * 26.0));
	} else if (u_shape == 1 || u_shape == 10) {
		a = smoothstep(1.0, 0.2, abs(q.x) / max(0.12, 1.0 - abs(q.y))) * smoothstep(1.0, 0.7, abs(q.y));
		c = mix(c, vec3(1.3, 0.62, 0.20), u_glow * smoothstep(0.35, 0.0, abs(q.x)) * (1.0 - v_age));
	} else if (u_shape == 2) {
		float w = 0.62 * sqrt(max(1.0 - q.y * q.y, 0.0)) * (0.75 + 0.35 * q.y) - 0.13 * smoothstep(0.55, 1.0, q.y) * (1.0 - smoothstep(0.0, 0.25, abs(q.x)));
		a = smoothstep(0.0, 0.08, w - abs(q.x));
		c *= 0.82 + 0.25 * q.y;
	} else if (u_shape == 3) {
		float w = 0.44 * pow(max(1.0 - q.y * q.y, 0.0), 0.8) * (1.0 - 0.3 * q.y);
		a = smoothstep(0.0, 0.07, w - abs(q.x));
		c *= mix(0.62, 1.0, smoothstep(0.0, 0.06, abs(q.x))) * (0.8 + 0.4 * v_seed);
	} else if (u_shape == 4) {
		a = smoothstep(1.0, 0.35, r + (noise - 0.5) * 0.7);
	} else if (u_shape == 5) {
		a = pow(max(1.0 - r * r, 0.0), 1.6) * smoothstep(v_age * 0.75 - 0.1, v_age * 0.75 + 0.45, noise + 0.35 * (1.0 - r)) * 0.55;
	} else if (u_shape == 6) {
		float blot = r + (textureLod(g_noise, UV * 0.16 + v_seed * 7.0, 1.0).r - 0.5) * 0.9 + (noise - 0.5) * 0.25;
		a = smoothstep(0.74, 0.62, blot) * 0.94;
	} else if (u_shape == 7) {
		float bend = q.x - 0.13 * q.y * q.y + 0.05;
		float w = 0.30 * pow(max(1.0 - q.y * q.y, 0.0), 0.5) * (1.0 + 0.3 * q.y);
		float barb = 0.85 + 0.3 * sin((q.y - abs(bend) * 1.6) * 34.0);
		a = smoothstep(0.0, 0.08, w * mix(1.0, barb, 0.15) - abs(bend));
		c *= mix(0.72, 1.0, smoothstep(0.0, 0.05, abs(bend)));
	} else if (u_shape == 8) {
		vec2 k = abs(q);
		a = exp(-r * r * 40.0) + 0.6 * smoothstep(0.40, 0.0, sqrt(k.x * k.y) * 3.2 + r * 0.42) + 0.12 * max(1.0 - r, 0.0);
		a *= 0.65 + 0.35 * sin(TIME * 9.0 + v_seed * 40.0);
		c = mix(c, vec3(1.0, 0.97, 0.9), exp(-r * r * 12.0));
	} else if (u_shape == 9) {
		float w1 = bell((r - 0.88) / 0.05);
		float w2 = bell((r - 0.55) / 0.06) * 0.35;
		float broken = textureLod(g_noise, vec2(atan(q.x, q.y) * 0.08 + v_seed, v_seed), 1.0).r;
		a = (w1 + w2) * smoothstep(0.25, 0.6, broken) * (1.0 - v_age);
	}
	a = sat(a * COLOR.a);
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	vec3 lit = c * (sky_light(vec3(0.0, 0.35 + 0.65 * abs(v_face), 0.0)) + g_sun_col / PI * (u_shape == 5 ? 0.6 : 0.35 + 0.5 * abs(v_face)));
	if (u_shape == 6) lit *= 0.5;
	vec3 shine = c * mix(1.7, 0.75, g_lamps);
	ALBEDO = mix(mix(lit, air.rgb, air.a), shine * (1.0 - air.a), u_glow) * a;
	ALPHA = a * mix(1.0, u_shape == 1 ? 0.8 : 0.35, u_glow);
	PREMUL_ALPHA_FACTOR = 1.0;
}
