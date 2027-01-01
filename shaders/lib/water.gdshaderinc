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
// Where a mirror ray begins to look, 0.35..1 of the first step: another place for each of four neighbours, see calm()
float first_look(vec2 at) { return 0.35 + 0.65 * fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))); }
// What a mirror ray meets on screen. rgb and how much to trust it. MIRROR_ENDS: metres before the eye beyond which nothing counts
vec4 mirror(vec3 from, vec3 dir, float jitter, mat4 proj, mat4 inv_proj) {
	const int STEPS = 22;                                // from water at one's feet 700 m far, or mountains break off in the lake
	float len = 0.35 + min(from.z * -0.05, 1.5);         // no longer than a low bank is deep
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
			float lo = before;
			float hi = t;
			float least = min(-(from.z + dir.z * before), q.z) - 0.3;      // what is nearer than all of this step only hides the place where the ray goes in
			// Keep the hit at hi. Its depth is already known, even if no closer hit is found.
			for (int k = 0; k < 5; k++) {
				float m = 0.5 * (lo + hi);
				vec3 sample_at = on_line(a + b * m, from.z + dir.z * m);
				float z = view_z(sample_at.xy, inv_proj);
				if (sample_at.z > z && z > least) {
					hi = m;
					q = sample_at;
					gap = q.z - z;
				} else {
					lo = m;
				}
			}
			if (gap < 0.6 + q.z * 0.04 + (hi - lo) * 2.0) {
				vec2 e = smoothstep(vec2(0.0), vec2(0.03, 0.08), q.xy) * smoothstep(vec2(1.0), vec2(0.97, 0.92), q.xy);
				return vec4(textureLod(u_screen, q.xy, 0.0).rgb, e.x * e.y);
			}
		}
		before = t;
		t += len;
		len *= 1.36;
	}
	return vec4(0.0);
}
// The four pixels of a block looked in four different places. Where they do not agree they share one mirror: loose dots become half
// tones. Where all of them met something each keeps its own, or the picture would be coarse. Not inside an if
vec4 calm(vec4 m, vec2 at) {
	vec2 odd = 0.5 - mod(floor(at), 2.0);
	vec4 all = vec4(m.rgb * m.a, m.a);
	all += dFdxFine(all) * odd.x;
	all += dFdyFine(all) * odd.y;
	all = max(all, vec4(0.0));
	return mix(m, vec4(all.rgb / max(all.a, 1e-4), min(all.a, 1.0)), smoothstep(0.02, 0.15, abs(all.a - m.a)));
}
// What the screen cannot show the land map still knows: the heights above the upper border of the picture, beyond its sides, and behind
// what stands in front. p: where the ray r leaves the water, tone: the colour of the heights here. a: how surely it runs into land
vec4 land_mirror(vec3 p, vec3 r, vec3 tone, float jitter) {
	float s = 14.0 + 6.0 * jitter, met = 0.0, sure = 0.0;
	for (int i = 0; i < 13; i++) {
		vec3 h = p + r * s;
		if (h.y > g_land.z + g_land.w || sure >= 1.0) break;
		float y = textureLod(g_height, land_uv(h.xz), max(log2(s * 0.10 * g_land.y / g_land.x), 0.0)).r * g_land.w + g_land.z;
		float k = smoothstep(-0.012, 0.012, (y - h.y) / s);
		if (k > sure) { sure = k; met = s; }
		s *= 1.32;
	}
	if (sure <= 0.0) return vec4(0.0);
	vec3 h = p + r * met;
	vec3 n = normalize(vec3(-r.x, 0.8, -r.z));
	vec3 c = tone * (sky_light(n) + g_sun_col * max(dot(n, g_sun_dir), 0.0) * far_sun(h) / PI);
	vec4 air = haze_at(p, h, 0.0);
	return vec4(mix(c, air.rgb, air.a), sure);
}
// the screen's mirror m with the land behind it
vec4 with_land(vec4 m, vec3 p, vec3 r, vec3 tone, float jitter) {
	if (m.a >= 1.0) return m;
	vec4 l = land_mirror(p, r, tone, jitter);
	l.a *= 1.0 - m.a;
	float a = m.a + l.a;
	return vec4((m.rgb * m.a + l.rgb * l.a) / max(a, 1e-4), a);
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
