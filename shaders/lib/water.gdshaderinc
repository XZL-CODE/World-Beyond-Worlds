// What makes water look like water, shared by the sea, rivers and pools. Include after air, light and land.
uniform sampler2D u_screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D u_wave_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D u_wave_b : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform vec4 g_sea;        // ripples, white caps, roughness, swell
global uniform vec3 g_sea_deep;
global uniform vec3 g_sea_clear;

// slope of one octave of ripples; scale 1 is natural size, larger is longer and slower
vec2 octave(sampler2D tex, vec2 p, float scale, float w) {
	vec4 s = texture(tex, p / (5.0 * scale)) * 2.0 - 1.0;
	float a = TIME * w / sqrt(scale);
	return (s.rg * cos(a) + s.ba * sin(a)) * 0.42;
}
vec2 ripples(vec2 p, float d) {
	const mat2 R1 = mat2(vec2(0.829, 0.559), vec2(-0.559, 0.829));
	const mat2 R2 = mat2(vec2(0.341, -0.940), vec2(0.940, 0.341));
	float fine = smoothstep(34.0, 4.0, d);
	vec2 s = octave(u_wave_a, p, 1.0, 6.48) * 0.75 + octave(u_wave_b, p, 1.0, 15.45) * 0.75;
	s += (octave(u_wave_a, R1 * p, 4.2, 6.48) * 0.6 + octave(u_wave_b, R1 * p + 1.7, 4.2, 15.45) * 0.5) * R1;
	if (fine > 0.0) s += octave(u_wave_b, R2 * p, 0.27, 15.45) * R2 * 0.42 * fine;
	return s;
}
float view_z(vec2 uv, mat4 inv_proj) {
	// the two rows that count; they do not ask where on the screen
	float z = textureLod(u_depth, uv, 0.0).r;
	return -(inv_proj[2].z * z + inv_proj[3].z) / (inv_proj[2].w * z + inv_proj[3].w);
}
vec3 on_line(vec4 c, float z) { return vec3(c.xy / c.w * 0.5 + 0.5, -z); }
// What a mirror ray meets on screen. rgb and how much to trust it. MIRROR_ENDS: metres before the eye beyond which nothing counts
vec4 mirror(vec3 from, vec3 dir, float jitter, mat4 proj, mat4 inv_proj) {
	const int STEPS = 18;
	float len = 0.35 + from.z * -0.05;
	// a straight line stays one on the screen: its place there is a + b * t before the division
	vec4 a = proj * vec4(from, 1.0), b = proj * vec4(dir, 0.0);
	float t = len * jitter;
	float before = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 q = on_line(a + b * t, from.z + dir.z * t);
		if (q.z < 0.05 || any(lessThan(q.xy, vec2(0.0))) || any(greaterThan(q.xy, vec2(1.0)))) return vec4(0.0);
#ifdef MIRROR_ENDS
		if (q.z > MIRROR_ENDS) return vec4(0.0);
#endif
		float gap = q.z - view_z(q.xy, inv_proj);
		if (gap > 0.0) {
			float lo = before, hi = t;
			for (int k = 0; k < 5; k++) {
				float m = 0.5 * (lo + hi);
				q = on_line(a + b * m, from.z + dir.z * m);
				if (q.z - view_z(q.xy, inv_proj) > 0.0) hi = m; else lo = m;
			}
			q = on_line(a + b * hi, from.z + dir.z * hi);
			gap = q.z - view_z(q.xy, inv_proj);
			if (gap < 0.6 + q.z * 0.04 + (hi - lo) * 2.0) {
				vec2 e = smoothstep(vec2(0.0), vec2(0.08), q.xy) * smoothstep(vec2(1.0), vec2(0.92), q.xy);
				return vec4(textureLod(u_screen, q.xy, 0.0).rgb, e.x * e.y);
			}
		}
		before = t;
		t += len;
		len *= 1.36;
	}
	return vec4(0.0);
}

struct Pool {
	vec3 p;        // place
	vec2 slope;    // of the surface, swell and ripples together
	float sigma;   // roughness left over from ripples too small to see
	float depth;   // straight down to the bed, from the land map
	float crest;   // 0..1, thin tops of waves
	float patchy;
	float web;     // foam lace
	float foam;    // extra foam 0..1
	float tint;    // how much of its own colour the water shows
};
