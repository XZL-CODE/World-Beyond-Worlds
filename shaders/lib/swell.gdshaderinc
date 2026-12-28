// The long waves that lift boats and lap the shore. core/sea.gd has the same sum for things that float.
const vec4 SWELL[6] = vec4[6](
	vec4(0.32, 0.947, 47.0, 0.170), vec4(-0.55, 0.835, 31.0, 0.115), vec4(0.83, 0.558, 19.0, 0.062),
	vec4(-0.12, 0.993, 12.5, 0.036), vec4(0.62, 0.785, 8.2, 0.021), vec4(-0.71, 0.704, 5.3, 0.012));

// height, slope along x, slope along z
vec3 swell(vec2 p, float t) {
	vec3 s = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		float k = 6.2831853 / SWELL[i].z;
		float a = dot(p, SWELL[i].xy) * k + t * sqrt(9.8 * k) + float(i) * 1.7;
		s += SWELL[i].w * vec3(sin(a), cos(a) * k * SWELL[i].xy);
	}
	return s;
}
