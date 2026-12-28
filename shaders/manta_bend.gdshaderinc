// How the wings of the sand manta bend. creatures/manta.gd has the same sums in bend(). Used by the body, and by the sand that leaves
// its edges, which has to know where they were a moment ago. Rest pose: flat along y 0, nose at z -4.6; see tools/bake/manta.py.
const float ROOT = 1.2;            // where a wing begins, metres from the middle
const float SPAN = 12.0;

mat2 spin(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

// beat: phase, how far, lift of the whole wing, curl of the tip. steer: one wing up, the other down
float wing_slope(float s, float side, float z, vec4 beat, float steer) {
	float wave = sin(beat.x - 1.55 * s - 0.27 * z);
	return beat.z + beat.w * s * s + side * steer * (0.3 + 0.7 * s) + beat.y * (0.28 + 0.72 * s) * (wave - 0.22);
}

vec3 wing(vec3 p, vec4 beat, float steer) {
	float x = abs(p.x), side = p.x < 0.0 ? -1.0 : 1.0;
	if (x <= ROOT) return p;
	float h = (x - ROOT) / 6.0;
	vec2 at = vec2(ROOT, 0.0);
	for (int i = 0; i < 6; i++) {
		float a = wing_slope((float(i) + 0.5) * h / (SPAN - ROOT), side, p.z, beat, steer);
		at += h * vec2(cos(a), sin(a));
	}
	float a = wing_slope((x - ROOT) / (SPAN - ROOT), side, p.z, beat, steer) * smoothstep(ROOT, ROOT + 1.5, x);
	return vec3(side * (at.x - sin(a) * p.y), at.y + cos(a) * p.y, p.z);
}
