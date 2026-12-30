// The seal of this game, cut into stone: 界外有界, worn at the edges. Read from the right, from top to bottom.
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

// p: -1..1 across the seal, y up. grit: 0..1, the grain of the stone. x: how far the block covers, y: how far it is cut away or worn there
vec2 seal_at(vec2 p, float grit, float soft) {
	vec2 q = abs(p) - 0.90;
	float block = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.08 + (grit - 0.5) * 0.10;
	vec2 cell = vec2(p.x > 0.0 ? 1.0 : -1.0, p.y > 0.0 ? 1.0 : -1.0);
	vec2 k = (p - cell * 0.43) / 0.355;
	float cut = cell.x > 0.0 ? (cell.y > 0.0 ? jie(k) : wai(k)) : (cell.y > 0.0 ? you(k) : jie(k));
	float line = 1.0 - smoothstep(-soft, soft, cut * 0.355 + (grit - 0.5) * 0.025);
	float bare = smoothstep(0.72, 0.80, grit + 0.10 * texture(g_noise, p * 2.7).b);
	return vec2(1.0 - smoothstep(-soft, soft, block), max(line * 0.92, bare * 0.5));
}
