// The sun of a painted world: a square seal of vermilion with four characters cut into it, 界外有界, worn at the edges.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
#include "lib/air.gdshaderinc"
uniform float u_show = 1.0;
uniform vec3 u_red = vec3(0.60, 0.036, 0.016);
uniform vec3 u_paper = vec3(0.84, 0.79, 0.70);

float bar(vec2 p, vec2 a, vec2 b, float w) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - w;
}
float frame(vec2 p, vec2 c, vec2 r, float w) {
	vec2 q = abs(p - c) - r;
	return abs(max(q.x, q.y)) - w;
}
// each character in -1..1, y up
float jie(vec2 p) {
	const float W = 0.095;
	float d = frame(p, vec2(0.0, 0.47), vec2(0.62, 0.36), W);
	d = min(d, bar(p, vec2(0.0, 0.83), vec2(0.0, 0.11), W));
	d = min(d, bar(p, vec2(-0.62, 0.47), vec2(0.62, 0.47), W));
	d = min(d, bar(p, vec2(0.0, -0.05), vec2(-0.78, -0.42), W));
	d = min(d, bar(p, vec2(0.0, -0.05), vec2(0.78, -0.42), W));
	d = min(d, bar(p, vec2(-0.27, -0.36), vec2(-0.34, -0.92), W));
	return min(d, bar(p, vec2(0.27, -0.36), vec2(0.27, -0.92), W));
}
float wai(vec2 p) {
	const float W = 0.095;
	float d = bar(p, vec2(-0.42, 0.88), vec2(-0.80, 0.22), W);
	d = min(d, bar(p, vec2(-0.50, 0.62), vec2(0.02, 0.62), W));
	d = min(d, bar(p, vec2(0.02, 0.62), vec2(-0.10, -0.20), W));
	d = min(d, bar(p, vec2(-0.10, -0.20), vec2(-0.78, -0.90), W));
	d = min(d, bar(p, vec2(-0.52, 0.22), vec2(-0.18, -0.02), W));
	d = min(d, bar(p, vec2(0.45, 0.90), vec2(0.45, -0.90), W));
	return min(d, bar(p, vec2(0.45, 0.20), vec2(0.84, -0.12), W));
}
float you(vec2 p) {
	const float W = 0.095;
	float d = bar(p, vec2(-0.82, 0.56), vec2(0.82, 0.56), W);
	d = min(d, bar(p, vec2(-0.02, 0.92), vec2(-0.78, -0.18), W));
	d = min(d, bar(p, vec2(-0.34, 0.20), vec2(-0.34, -0.90), W));
	d = min(d, bar(p, vec2(-0.34, 0.20), vec2(0.55, 0.20), W));
	d = min(d, bar(p, vec2(0.55, 0.20), vec2(0.55, -0.90), W));
	d = min(d, bar(p, vec2(-0.34, -0.16), vec2(0.55, -0.16), W));
	return min(d, bar(p, vec2(-0.34, -0.50), vec2(0.55, -0.50), W));
}

void fragment() {
	vec2 p = vec2(1.0 - UV.x, 1.0 - UV.y) * 2.2 - 1.1;
	float grit = texture(g_noise, p * 0.31).r * 0.6 + texture(g_noise, p * 1.1).g * 0.4;
	vec2 q = abs(p) - 0.90;
	float block = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.08 + (grit - 0.5) * 0.10;
	// read from the right, top to bottom
	vec2 cell = vec2(p.x > 0.0 ? 1.0 : -1.0, p.y > 0.0 ? 1.0 : -1.0);
	vec2 k = (p - cell * 0.43) / 0.355;
	float cut = cell.x > 0.0 ? (cell.y > 0.0 ? jie(k) : wai(k)) : (cell.y > 0.0 ? you(k) : jie(k));
	float soft = max(fwidth(p.x) * 1.2, 0.012);
	float line = 1.0 - smoothstep(-soft, soft, cut * 0.355 + (grit - 0.5) * 0.025);
	float bare = smoothstep(0.72, 0.80, grit + 0.10 * texture(g_noise, p * 2.7).b);
	vec3 red = u_red * (0.82 + 0.36 * grit) * max(max(g_sun_col.r, 0.9) * 0.62, 0.6);
	ALBEDO = mix(red, u_paper * 0.95, max(line * 0.92, bare * 0.5));
	ALPHA = u_show * (1.0 - smoothstep(-soft, soft, block));
}
