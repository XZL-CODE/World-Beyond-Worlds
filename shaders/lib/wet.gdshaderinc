// Sunlight and water: the net of light on the sea bed, and what the surface throws back up onto hulls and cliffs.
global uniform sampler2D g_caustic : repeat_enable, filter_linear_mipmap;

float net(vec2 q, float bias) {
	const mat2 R = mat2(vec2(0.766, 0.643), vec2(-0.643, 0.766));
	float a = texture(g_caustic, q / 6.1 + TIME * vec2(0.021, 0.013), bias).r;
	float b = texture(g_caustic, R * q / 7.7 + 0.37 - TIME * vec2(0.017, -0.019), bias).r;
	return min(a, b) * 3.4;
}
float under_light(vec3 p) {
	float deep = g_sky.w - p.y;
	if (deep <= 0.0 || g_rock_mix.z < 0.01) return 1.0;
	vec2 bent = g_sun_dir.xz / 1.33;
	vec2 q = p.xz + bent / sqrt(max(1.0 - dot(bent, bent), 0.2)) * deep;
	return mix(1.0, net(q, min(deep * 0.35, 4.0)), smoothstep(0.0, 0.7, deep) * exp(-deep * 0.09));
}
vec3 water_light(vec3 p, vec3 n) {
	float up = p.y - g_sky.w;
	float nl = dot(n, vec3(g_sun_dir.x, -g_sun_dir.y, g_sun_dir.z));
	if (nl <= 0.0 || g_sun_dir.y < 0.04 || up > 8.0 || up < 0.0 || g_rock_mix.z < 0.01) return vec3(0.0);
	float k = net(p.xz + g_sun_dir.xz / g_sun_dir.y * up, 0.5 + up * 0.4);
	float F = 0.025 + 0.97 * pow(max(1.0 - g_sun_dir.y, 0.0), 5.0);
	return g_sun_col * F * nl * k * k * exp(-up * 0.30) * 2.2;
}
