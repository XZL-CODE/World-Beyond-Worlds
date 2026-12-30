// Leaves close to the lens, and those between it and the traveller, are cut away, each along a line of its own:
// one looks through a torn opening in the crown instead of losing sight of the traveller.
// What comes near the lens thins out grain by grain first. on: FRAGCOORD.xy
bool cut_open(vec3 p, float own, vec2 on) {
	vec3 to = g_feet.xyz + vec3(0.0, 1.0, 0.0) - g_eye;
	vec3 at = p - g_eye;
	float far = length(to);
	float k = dot(at, to) / max(far * far, 0.01);
	float off = length((at - to * k) * vec3(1.0, 0.8, 1.0));
	float hole = (0.8 + 1.0 * own) * mix(0.6, 1.0, k) * smoothstep(1.0, 0.86, k) * smoothstep(12.0, 9.0, far);
	float grain = fract(52.9829189 * fract(dot(on, vec2(0.06711056, 0.00583715))));
	return (k > 0.0 && off < hole) || length(at) < 1.5 + 1.6 * own + 0.2 * grain;
}
