// Rock as a painter builds it: bare paper for the face, axe-cut strokes dragged down it, darker in the clefts and towards the top,
// thinning out where the mist begins. The strokes keep their size in the picture: far cliffs get few and broad ones.
// The pigments lie underneath: ochre at the foot, malachite, azurite at the top. They show where the paper is not hushed.

float dragged(vec2 q) {
	float bend = texture(g_noise, q * 0.31).g - 0.5;
	q.x += bend * 0.9;
	float a = texture(g_noise, q * vec2(0.23, 0.050)).r;
	float b = texture(g_noise, q * vec2(0.71, 0.115) + 0.37).g;
	float c = texture(g_noise, q * vec2(2.30, 0.210) + 0.71).r;
	return a * 0.46 + b * 0.34 + c * 0.20;
}
float dabbed(vec2 q) {
	float a = texture(g_noise, q * 0.083).g;
	float b = texture(g_noise, q * vec2(0.42, 0.19) + a).r;
	return a * 0.5 + b * 0.5;
}
// Paper that has not been coloured is lit up again: hushed() darkens, and an ink picture is mostly white.
vec3 on_paper(vec3 c, vec2 p) {
	return hushed(c, p) * mix(1.0, 2.1, hush_at(p));
}
float strokes(vec3 p, vec3 w, float k) {
	float s = 0.0;
	if (w.x > 0.02) s += w.x * dragged(p.zy * k);
	if (w.z > 0.02) s += w.z * dragged(p.xy * k + 5.3);
	if (w.y > 0.02) s += w.y * dabbed(p.xz * k);
	return s;
}
// open: how much sky the place sees
vec3 ink_rock(vec3 p, vec3 n, float d, float open, out vec3 nn, out float cavity) {
	nn = vec3(0.0);
	vec3 w = tri_w(n);
	vec4 m = tri_rock(p + 11.3, w, 0.049, 0.40, nn);
	vec4 a = tri_rock(p, w, 0.19, 0.55, nn);
	cavity = m.g * 0.45 + a.g * 0.55;
	float up = p.y - g_sky.w;
	float level = clamp(log2(max(d, 1.0) / 13.0), 0.0, 5.0);
	float k = exp2(-floor(level));
	float s = mix(strokes(p, w, k), strokes(p, w, k * 0.5), smoothstep(0.2, 0.8, fract(level)));
	float foot = smoothstep(62.0, 2.0, up + (m.r - 0.5) * 34.0);
	float top = smoothstep(60.0, 170.0, up + (m.r - 0.5) * 50.0);
	float t = s + (0.52 - cavity) * 0.42 + (0.62 - open) * 0.22 + top * 0.07 - foot * 0.12 - 0.07 * w.y;
	float ink = smoothstep(0.47, 0.60, t);
	float wash = smoothstep(0.38, 0.62, t + (texture(g_noise, p.xz * 0.012 + p.y * 0.009).g - 0.5) * 0.5);
	vec3 c = mix(g_rock_seam, g_rock_warm, smoothstep(4.0, 58.0, up + (a.r - 0.5) * 40.0));
	c = mix(c, g_rock_cool, smoothstep(70.0, 140.0, up + (m.r - 0.5) * 70.0));
	c *= mix(1.12, 0.62, wash);
	return mix(c, c * 0.10 + 0.006, ink * (0.90 - 0.35 * foot) * mix(1.0, 0.45, smoothstep(70.0, 320.0, d))) * g_rock_mix.w;
}
