// The skin of the sand manta: dune-coloured, combed by dark ripples, set with pale constellations; cream below. Sand always runs off it.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "manta.gdshaderinc"
uniform float u_glow = 0.0;        // the constellations shine after it has leapt out of the ground

void vertex() {
	v_aux = CUSTOM0;
	float part = floor(CUSTOM0.y * 5.0 + 0.5);
	v_rest = VERTEX;
	v_pos = laid(MODEL_MATRIX, VERTEX, VERTEX, UV.x, part);
	vec3 n = NORMAL;
	if (!IN_SHADOW_PASS) {
		// the normal follows the stretch of the whole bend
		const float e = 0.06;
		vec3 a = laid(MODEL_MATRIX, VERTEX, VERTEX + vec3(e, 0.0, 0.0), UV.x, part) - v_pos;
		vec3 b = laid(MODEL_MATRIX, VERTEX, VERTEX + vec3(0.0, e, 0.0), UV.x + e, part) - v_pos;
		vec3 c = laid(MODEL_MATRIX, VERTEX, VERTEX + vec3(0.0, 0.0, e), UV.x, part) - v_pos;
		n = normalize(cross(b, c) * n.x + cross(c, a) * n.y + cross(a, b) * n.z);
		v_t = normalize(c);
	}
	v_n = n;
	VERTEX = (vec4(v_pos - MODEL_MATRIX[3].xyz, 0.0) * MODEL_MATRIX).xyz;
	NORMAL = (vec4(n, 0.0) * MODEL_MATRIX).xyz;
}

// points of light, few of them big
vec2 star(vec2 q, float size, float keep) {
	vec2 id = floor(q / size);
	vec2 h = hash22(id + 17.0);
	float r = length((fract(q / size) - 0.2 - 0.6 * h) * size);
	float big = pow(hash12(id + 31.0), 3.0);
	float w = size * (0.055 + 0.075 * big);
	float soft = max(fwidth(q.x) + fwidth(q.y), 0.01) * 0.7;
	return vec2(smoothstep(w + soft, w - soft, r) * step(hash12(id + 23.0), keep), hash12(id + 2.0) * 6.28);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 n = normalize(v_n);
	vec3 aft = normalize(v_t);
	vec3 out_ = cross(aft, n);
	float part = floor(v_aux.y * 5.0 + 0.5);
	vec3 q = v_rest;
	float x = abs(q.x);
	float near = smoothstep(70.0, 12.0, d);
	vec4 big = texture(g_noise, q.xz * 0.043);
	vec4 mid = texture(g_noise, q.xz * 0.171 + 0.3);
	vec4 fine = texture(g_noise, q.xz * 0.83 + q.y);
	vec3 crest = mix(g_sand_a, g_sand_b, 0.35 + 0.4 * mid.r) * vec3(0.98, 0.90, 0.82);
	vec3 dark = vec3(0.215, 0.098, 0.062);
	vec3 cream = vec3(0.70, 0.595, 0.455);
	vec3 c = crest;
	vec3 glow = vec3(0.0);
	float ao = COLOR.a;
	float rough = 0.86;
	float trans = v_aux.z * 0.55;

	if (part < 0.5) {
		// ripples that follow the front edge and crowd together towards the tip, broken here and there as on a dune
		float along = UV.y * 8.2 + (big.r - 0.5) * 2.6 + (mid.g - 0.5) * 0.9 + 0.035 * x;
		float thin = fwidth(along);
		float k = smoothstep(0.9, 0.3, thin);
		float wave = 0.5 + 0.5 * cos(along * TAU);
		float room = smoothstep(0.30, 0.56, big.g * 0.55 + mid.b * 0.45) * smoothstep(0.02, 0.10, UV.y);
		float band = mix(0.42, smoothstep(0.30, 0.74, wave), k) * (0.40 + 0.60 * room);
		vec3 back = mix(crest, dark, band * 0.80);
		// darker down the middle and along the hind edge, two pale shoulders
		back = mix(back, dark * 0.85, 0.62 * exp(-pow(abs(q.x / 0.75), 2.0)) * smoothstep(-4.4, -1.6, q.z) + 0.55 * smoothstep(0.90, 1.0, UV.y));
		float shoulder = exp(-pow(abs((x - 3.3 - 0.35 * (q.z + 1.4)) / 1.15), 2.0) - pow(abs((q.z + 1.15 + 0.3 * x * 0.4) / 0.62), 2.0));
		back = mix(back, cream * 1.03, sat(shoulder * 1.5 - 0.25 + (fine.r - 0.5) * 0.7) * 0.72);
		back *= 0.86 + 0.28 * fine.g;
		// worn: the front edge is rubbed pale, thin beds of stone show where it is highest
		back = mix(back, cream, smoothstep(0.05, 0.0, UV.y + (fine.r - 0.5) * 0.04) * 0.5);
		back *= 1.0 - 0.16 * smoothstep(0.55, 0.75, texture(g_noise, vec2(q.y * 1.9 + mid.r * 0.2, 0.31)).r) * smoothstep(2.6, 1.4, x);
		// constellations
		float where_ = smoothstep(0.42, 0.60, mid.b * 0.45 + big.b * 0.55) * 0.80 + 0.10;
		where_ *= smoothstep(1.0, 2.2, x) * smoothstep(0.04, 0.16, UV.y) * smoothstep(1.0, 0.86, UV.y);
		vec2 a = star(q.xz, 0.52, where_ * 0.75);
		vec2 b = star(q.xz + 40.0, 1.15, where_);
		float spots = max(a.x * 0.75, b.x);
		back = mix(back, vec3(0.76, 0.66, 0.51), spots * 0.88);
		float shine = max(g_lamps * g_lamps * 0.55, u_glow);
		glow = vec3(1.0, 0.80, 0.50) * (a.x * (0.6 + 0.4 * sin(TIME * 0.8 + a.y)) * 0.6 + b.x * (0.7 + 0.3 * sin(TIME * 0.5 + b.y))) * shine;

		vec3 low = cream * (0.80 + 0.34 * fine.g);
		low = mix(low, dark * 1.7, smoothstep(0.62, 0.78, mid.g * 0.6 + fine.b * 0.4) * 0.35 * smoothstep(0.5, 3.0, x));
		// five slits a side, and the freckles by which one is told from another
		float g = (q.z + 2.75 - 0.16 * (x - 1.0) * (x - 1.0)) / 0.52;
		float slit = smoothstep(0.17, 0.05, abs(fract(g) - 0.5)) * step(0.0, g) * step(g, 5.0) * smoothstep(0.45, 0.60, x) * smoothstep(1.62 - 0.08 * g, 1.42 - 0.08 * g, x);
		low = mix(low, vec3(0.16, 0.070, 0.050), slit * 0.85);
		vec2 f = star(q.xz + 90.0, 0.42, 0.5 * smoothstep(3.2, 1.0, length(q.xz - vec2(0.0, 1.8))));
		low = mix(low, dark, f.x * 0.75);
		c = mix(back, low, smoothstep(0.32, 0.62, v_aux.x + (fine.r - 0.5) * 0.35));
		ao *= 1.0 - 0.5 * slit;
		float up = 1.0 - v_aux.x;
		n = normalize(n + aft * sin(along * TAU) * 0.20 * k * room * up + (aft * (fine.r - 0.5) + out_ * (fine.b - 0.5)) * 0.42 * near + (aft * (mid.r - 0.5) + out_ * (mid.g - 0.5)) * 0.22);
		float comb = (UV.y * 8.2 * 6.0 + mid.r * 7.0) * TAU;
		n = normalize(n + aft * cos(comb) * 0.10 * smoothstep(2.6, 0.9, fwidth(comb)) * up);
	} else if (part < 1.5) {
		c = mix(mix(crest * 0.72, dark, 0.35 + 0.5 * smoothstep(0.2, 0.9, UV.y)), cream, v_aux.x);
		c *= 0.82 + 0.36 * fine.g;
		c = mix(c, dark, 0.45 * smoothstep(0.55, 0.95, 0.5 + 0.5 * sin(UV.y * 34.0 + mid.r * 5.0)) * (1.0 - v_aux.x) );
		trans = 0.35;
	} else if (part < 2.5) {
		c = mix(dark * 1.35, cream * 0.8, v_aux.x * 0.6);
		c = mix(c, crest, 0.55 * smoothstep(0.35, 0.75, 0.5 + 0.5 * sin(q.z * 5.2 + mid.r * 3.0)) * smoothstep(17.0, 9.0, q.z));
		c *= 0.80 + 0.4 * fine.g;
	} else if (part < 3.5) {
		// a dark amber eye with a pupil like a dune's crest, and a lid that comes down
		vec2 e = (UV - 0.5) * 2.0;
		float r = length(e);
		float fan = texture(g_noise, vec2(atan(e.x, e.y) * 0.9, r * 0.35)).r;
		float sag = 0.10 - 0.30 * smoothstep(0.0, 0.6, abs(e.x));
		float hole = smoothstep(0.42, 0.36, length(e * vec2(0.70, 1.15))) * smoothstep(sag + 0.13, sag, e.y);
		vec3 iris = mix(vec3(0.16, 0.075, 0.022), vec3(0.46, 0.27, 0.085), fan * smoothstep(0.70, 0.34, r) * 1.3);
		c = mix(iris, vec3(0.045, 0.036, 0.032), smoothstep(0.60, 0.72, r)) * (1.0 - 0.95 * hole);
		glow = vec3(1.0, 0.62, 0.24) * u_shiver.w * 0.35 * smoothstep(0.62, 0.30, r) * (1.0 - hole) * (0.35 + fan) * (0.4 + g_lamps);
		rough = 0.07;
		float shut = step(1.15 - 2.3 * u_shiver.z, (q.y - EYE.y) / 0.25);
		c = mix(c, dark * 1.25, shut);
		glow *= 1.0 - shut;
		rough = mix(rough, 0.86, shut);
		ao = 1.0;
		trans = 0.0;
	} else {
		c = vec3(0.060, 0.026, 0.022);
		ao *= 0.35;
	}

	if (part < 2.5) {
		// sand that never quite comes off: lying in the hollows, running aft in threads, heaped where it meets the ground
		vec3 grain = mix(g_sand_a, g_sand_b, 0.35 + 0.65 * fine.r);
		float level = smoothstep(0.25, 0.85, n.y);
		float t = TIME * 0.21;
		float run = texture(g_noise, vec2(q.x * 0.46 + mid.r * 0.42, q.z * 0.115 - t)).r * 0.52 + texture(g_noise, vec2(q.x * 1.25 + big.r * 0.60, q.z * 0.33 - t * 2.3)).g * 0.48;
		run += (fine.g - 0.5) * 0.10;                                        // a thread has no edge, it is made of grains
		float thread = smoothstep(0.60 - 0.22 * u_sand.y, 0.92 - 0.22 * u_sand.y, run) * smoothstep(0.02, 0.25, u_sand.y);
		float lie = smoothstep(0.60, 0.80, big.a * 0.0 + mid.r * 0.40 + fine.b * 0.30 + (1.0 - ao) * 0.9 + 0.16 * u_sand.x) * u_sand.x;
		float foot = smoothstep(0.30, 0.02, v_pos.y - land_y(v_pos.xz) + (fine.g - 0.5) * 0.22) * u_pose.w;
		float s = sat(max(max(thread * 0.72, lie * 0.55) * level, foot * 0.92));
		c = mix(c, grain, s);
		glow *= 1.0 - s * 0.7;
		n = normalize(n + aft * (run - 0.5) * 0.5 * thread * level);
	}
	float hush = hush_at(v_pos.xz);
	c = mix(c, vec3(luma(c)) * vec3(0.50, 0.53, 0.60), hush * 0.9);
	ao = ao / (1.0 - 0.5 * luma(c) * (1.0 - ao));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = part > 2.5 && part < 3.5 ? 0.6 : 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao;
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(n);
	vec3 r = reflect(rd, n);
	v_rad = rough > 0.7 ? sky_light(r) * PI * 0.5 : mix(g_amb_down * 0.3, sky_seen(r, rough), smoothstep(-0.3, 0.15, r.y));
	EMISSION = glow * (1.0 - hush) + c * wave_glow(v_pos) + wave_glow(v_pos) * 0.12;
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = far_sun(v_pos);
	v_trans = trans;
	BASK
}
WBW_LIGHT
