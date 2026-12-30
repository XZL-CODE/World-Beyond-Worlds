// Jointed, ledged, lichened rock, sampled in world space so cliffs, boulders and terrain are one continuous stone.
#define ROCK_SLOPE 1.6
global uniform sampler2D g_rock : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform vec3 g_rock_warm;
global uniform vec3 g_rock_cool;
global uniform vec3 g_rock_seam;   // the ochre in the bedding lines
global uniform vec4 g_rock_mix;    // bedding strength, lichen, tide line, overall brightness

// how much each of the three sides counts. What would be less than a fiftieth is nothing at all, and need not be looked up:
// ground up to 24 degrees steep has only one side
vec3 tri_w(vec3 n) {
	vec3 w = pow(abs(n), vec3(5.0));
	w = max(w / (w.x + w.y + w.z) - 0.02, 0.0);
	return w / (w.x + w.y + w.z);
}
// The same for a surface whose triangles may look another way than n. Laid on from a side they are seen edgewise from, a texture is smeared
// along them: there the triangle's own sides count, everywhere else those of n, which change smoothly from one triangle to the next.
vec3 tri_w_on(vec3 n, vec3 face) {
	vec3 w = tri_w(n);
	return mix(tri_w(face), w, smoothstep(0.30, 0.55, dot(w, abs(face))));
}
// r tone, g crevice to edge; the slope is added into nn
vec4 tri_rock(vec3 p, vec3 w, float s, float bump, inout vec3 nn) {
	bump *= ROCK_SLOPE;
	vec4 x = vec4(0.5), y = vec4(0.5), z = vec4(0.5);
	if (w.x > 0.0) x = texture(g_rock, p.zy * s);
	if (w.y > 0.0) y = texture(g_rock, p.xz * s);
	if (w.z > 0.0) z = texture(g_rock, p.xy * s);
	vec2 bx = x.ba * 2.0 - 1.0, by = y.ba * 2.0 - 1.0, bz = z.ba * 2.0 - 1.0;
	nn += bump * (vec3(0.0, bx.y, bx.x) * w.x + vec3(by.x, 0.0, by.y) * w.y + vec3(bz.x, bz.y, 0.0) * w.z);
	return x * w.x + y * w.y + z * w.z;
}
// w: how much each side counts, see tri_w
vec3 rock_from(vec3 p, vec3 n, vec3 w, float d, out vec3 nn, out float cavity) {
	nn = vec3(0.0);
	float big = texture(g_noise, p.xz * 0.017 + p.y * 0.021).r;
	vec4 m = tri_rock(p + 11.3, w, 0.049, 0.55, nn);
	vec4 a = tri_rock(p, w, 0.19, 0.85, nn);
	vec4 b = a;
	float mid = 1.0 - smoothstep(60.0, 140.0, d);
	if (mid > 0.0) b = mix(a, tri_rock(p + 3.7, w, 0.83, 0.62 * mid, nn), mid);
	float near = 1.0 - smoothstep(5.0, 22.0, d);
	if (near > 0.0) b = mix(b, 0.45 * b + 0.55 * tri_rock(p, w, 3.1, 0.5 * near, nn), near);
	// bedding: ledge after ledge across a cliff, nothing on the flat
	float steep = 1.0 - smoothstep(0.35, 0.8, abs(n.y));
	float lay = p.y * 0.085 + big * 0.30 + p.x * 0.0021;
	float s0 = texture(g_noise, vec2(lay, 0.37)).g;
	float s1 = texture(g_noise, vec2(lay + 0.006, 0.37)).g;
	nn.y -= clamp((s1 - s0) * 9.0, -0.7, 0.7) * steep * g_rock_mix.x;
	cavity = m.g * 0.22 + a.g * 0.46 + b.g * 0.32;
	vec3 c = mix(g_rock_cool, g_rock_warm, smoothstep(0.22, 0.78, a.r * 0.45 + s0 * 0.35 + m.r * 0.25));
	c = mix(c, g_rock_seam, 0.42 * smoothstep(0.60, 0.80, s0) * (0.4 + 0.6 * steep) * g_rock_mix.x);
	// edges worn pale, crevices dark
	c *= 0.30 + 1.35 * smoothstep(0.12, 0.95, cavity);
	c *= (0.74 + 0.52 * b.r) * g_rock_mix.w;
	float li = smoothstep(0.60, 0.76, texture(g_noise, p.xz * 0.11 + p.y * 0.07).g + (b.r - 0.5) * 0.2);
	li *= smoothstep(-0.1, 0.5, n.y) * smoothstep(1.2, 2.6, p.y - g_sky.w) * g_rock_mix.y;
	c = mix(c, vec3(0.33, 0.335, 0.235) * (0.6 + 0.7 * cavity), li * 0.6);
	// between the tides: a band of dark weed, and a pale salt line above it
	float edge = p.y - g_sky.w + (big - 0.5) * 0.7 + (b.r - 0.5) * 0.25;
	c = mix(c, vec3(0.040, 0.055, 0.034) * (0.5 + cavity), 0.88 * g_rock_mix.z * smoothstep(0.62, 0.1, edge) * smoothstep(-3.0, -0.2, edge));
	c = mix(c, c * 1.3 + 0.02, g_rock_mix.z * smoothstep(0.55, 0.9, edge) * smoothstep(1.7, 1.0, edge));
	return c;
}
vec3 rock_surf(vec3 p, vec3 n, float d, out vec3 nn, out float cavity) { return rock_from(p, n, tri_w(n), d, nn, cavity); }
// lying snow. The lie of the face decides whether it holds; small bumps only bite its edge
vec3 snow_on(vec3 c, vec3 n, vec3 face, vec3 p, float bias, inout float rough) {
	float snow = g_weather.z;
	if (snow < 0.01) return c;
	float drift = texture(g_noise, p.xz * 0.11).r * 0.6 + texture(g_noise, p.xz * 0.43).g * 0.4 - 0.5;
	float up = mix(face.y, n.y, 0.42) + drift * 0.34 + bias;
	float k = smoothstep(0.50, 0.70, up);
	k = max(k, 0.42 * smoothstep(0.12, 0.62, up) * smoothstep(0.1, 0.7, n.y));
	k *= smoothstep(0.15, 0.7, p.y - g_sky.w) * smoothstep(0.0, 0.6, snow - (1.0 - k) * 0.3);
	rough = mix(rough, 0.75, k);
	return mix(c, vec3(0.80, 0.84, 0.90), k);
}
