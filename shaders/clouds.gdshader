// Paints the cloud panorama a strip at a time. Colour is premultiplied; alpha is how much sky shows through.
// The marched shell is a small planet (520 units round, heights in hundreds of metres), so clouds sink to the horizon.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
#define PAINTING_CLOUDS
#include "lib/air.gdshaderinc"
uniform sampler3D u_volume : repeat_enable, filter_linear;
uniform vec4 u_cloud = vec4(0.5, 1.3, 3.6, 0.0);  // cover, base, top, drift
uniform vec3 u_sun;
uniform vec3 u_amb;
uniform vec3 u_dir = vec3(0.3, 0.6, 0.5);
uniform float u_cirrus = 0.3;
uniform vec2 u_strip = vec2(0.0, 1.0);
uniform int u_steps = 60;
const float EARTH = 520.0;

float shell(vec3 d, float h) {
	float b = d.y * EARTH;
	return -b + sqrt(b * b + 2.0 * EARTH * h + h * h);
}
float altitude(vec3 p) { return length(p + vec3(0.0, EARTH, 0.0)) - EARTH; }
float density(vec3 p, bool fine) {
	float h = (altitude(p) - u_cloud.y) / (u_cloud.z - u_cloud.y);
	if (h <= 0.0 || h >= 1.0) return 0.0;
	vec3 q = p + vec3(u_cloud.w, 0.0, u_cloud.w * 0.35);
	float field = textureLod(g_noise, q.xz * 0.0105, 0.0).r * 0.7 + textureLod(g_noise, q.zx * 0.034 + 0.3, 0.0).g * 0.3;
	float far = smoothstep(3.0, 16.0, length(p.xz));
	float cover = u_cloud.x * mix(0.72, 1.1, far) + (field - 0.5) * 1.15;
	float shape = smoothstep(0.0, 0.07, h) * (1.0 - smoothstep(0.1 + 0.75 * sat(field * 1.5 - 0.25), 1.0, h));
	float n = textureLod(u_volume, q * vec3(0.115, 0.16, 0.115), 0.0).r;
	float mass = smoothstep(0.34, 0.60, field + 0.3 * (u_cloud.x - 0.45));
	float d = n * shape - (1.0 - cover) * 0.74 - (1.0 - mass) * 0.5;
	if (d <= 0.0) return 0.0;
	if (fine) {
		float e = textureLod(u_volume, q * 0.47 + n * 0.12, 0.0).r * 0.65 + textureLod(u_volume, q * 1.31, 0.0).r * 0.35;
		d -= (1.0 - e) * 0.27 * (1.0 - sat(d * 2.2));
	}
	return sat(d * 3.4);
}
float hg(float c, float g) { return (1.0 - g * g) / (4.0 * PI * pow(max(1.0 + g * g - 2.0 * g * c, 0.0), 1.5)); }

void fragment() {
	vec2 at = vec2(mix(u_strip.x, u_strip.y, UV.x), UV.y);
	float az = (at.x - 0.5) * 2.0 * PI;
	float y = at.y * at.y;
	float r = sqrt(max(1.0 - y * y, 0.0));
	vec3 d = vec3(sin(az) * r, y, cos(az) * r);
	vec3 col = vec3(0.0);
	float T = 1.0;
	float t0 = shell(d, u_cloud.y), t1 = min(shell(d, u_cloud.z), t0 + 22.0);
	float c = dot(d, u_dir);
	float phase = mix(hg(c, 0.72), hg(c, -0.22), 0.45) * 4.0 * PI * 0.55 + 0.3;
	float dt = (t1 - t0) / float(u_steps);
	float t = t0 + dt * hash12(FRAGCOORD.xy + 7.0 + u_strip.x * 913.0);
	bool inside = false;
	for (int i = 0; i < u_steps; i++) {
		vec3 p = d * t;
		float rho = density(p, true);
		if (rho > 0.002 && !inside) {
			// go in at the skin of the cloud: how deep in it the first sample falls by chance would show as grain
			float lo = t - dt, hi = t;
			for (int k = 0; k < 4; k++) {
				float m = 0.5 * (lo + hi);
				if (density(d * m, true) > 0.002) hi = m; else lo = m;
			}
			float first = density(d * (hi + 0.5 * dt), true);
			if (first > 0.002) {
				t = hi + 0.5 * dt;
				p = d * t;
				rho = first;
			}
		}
		inside = rho > 0.002;
		if (inside) {
			float od = 0.0, st = 0.12;
			vec3 q = p;
			for (int k = 0; k < 6; k++) {
				q += u_dir * st;
				od += density(q, k < 2) * st;
				st *= 1.7;
			}
			float h = sat((altitude(p) - u_cloud.y) / (u_cloud.z - u_cloud.y));
			float beer = max(exp(-od * 5.2), 0.34 * exp(-od * 1.25));
			float powder = 1.0 - 0.62 * exp(-rho * 5.0);
			vec3 L = u_sun * beer * powder * phase + u_amb * mix(0.42, 1.05, h);
			float a = 1.0 - exp(-rho * dt * 7.0);
			col += T * a * mix(sky_base(d, 0.0), L, exp(-t / 24.0));
			T *= 1.0 - a;
			if (T < 0.01) break;
		}
		t += dt;
	}
	if (u_cirrus > 0.001 && d.y > 0.03) {
		vec2 q = d.xz / (d.y + 0.12) * 0.06 + u_cloud.w * 0.004;
		float w = textureLod(g_noise, q * vec2(0.6, 2.6) + 0.2 * textureLod(g_noise, q * 0.8, 0.0).rg, 0.0).r;
		float m = textureLod(g_noise, q * 0.45 + 0.4, 0.0).g;
		float a = u_cirrus * smoothstep(0.42, 0.95, w) * smoothstep(0.35, 0.75, m) * smoothstep(0.03, 0.3, d.y);
		col += T * a * (u_sun * (0.35 + 0.4 * hg(c, 0.6)) + u_amb * 0.8);
		T *= 1.0 - a;
	}
	COLOR = vec4(col, T);
}
