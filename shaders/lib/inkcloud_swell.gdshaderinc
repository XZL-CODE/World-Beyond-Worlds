// How high the sea of cloud lies here. Long slow hills with rounded backs, and smaller ones that run across them.
global uniform float g_time;

float cloud_height(vec2 p) {
	float t = g_time;
	float a = textureLod(g_noise, p * 0.0019 + t * vec2(0.00042, 0.00016), 0.0).r;
	float b = textureLod(g_noise, p * 0.0057 - t * vec2(0.00030, -0.00055), 0.0).g;
	float c = textureLod(g_noise, p * 0.0163 + t * vec2(-0.0009, 0.0012), 0.0).r;
	return (a - 0.5) * 17.0 + (1.0 - abs(2.0 * b - 1.0) - 0.6) * 7.0 + (c - 0.5) * 4.0;
}
