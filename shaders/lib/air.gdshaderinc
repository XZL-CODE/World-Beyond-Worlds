// The air every world shares: a hand-painted sky gradient, the haze that hangs in it, the light it gives.
// All values are linear and set whenever the hour changes by Sky3D (core/sky.gd).
#define PI 3.14159265

global uniform vec3 g_sun_dir;   // towards the sun, or the moon at night
global uniform vec3 g_sun_col;
global uniform vec3 g_zenith;
global uniform vec3 g_mid;
global uniform vec3 g_horizon;
global uniform vec3 g_glow;      // the warm side of the sky
global uniform vec4 g_haze;      // even haze per metre, low mist per metre, mist height, air in front of the giants
global uniform vec3 g_amb_up;
global uniform vec3 g_amb_side;
global uniform vec3 g_amb_down;
global uniform vec4 g_sky;       // stars 0..1, dome radius, moon 0..1, water level
global uniform vec4 g_weather;   // wind 0..1, wetness, snow, cloud shadow strength
global uniform sampler2D g_noise : repeat_enable, filter_linear_mipmap;
global uniform sampler2D g_hush : repeat_disable, filter_linear;   // r: how much colour is missing here
global uniform sampler2D g_shade : repeat_disable, filter_linear;  // r: height below which hills block the sun
#ifndef PAINTING_CLOUDS
global uniform sampler2D g_clouds : repeat_enable, filter_linear;  // three panoramas, one above another: two on show, one being painted
global uniform vec3 g_clouds_w;  // how much of each is on show
#endif
global uniform vec4 g_land;      // span, samples across, lowest, height range
global uniform vec4 g_wave;      // the ring of returning colour: centre x z, radius, strength

float sat(float x) { return clamp(x, 0.0, 1.0); }
float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
vec2 hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

vec3 sky_base(vec3 d, float peak) {
	float e = max(d.y, 0.0);
	float t = pow(max(e, 0.0), 0.45);
	vec3 c = mix(g_horizon, g_mid, smoothstep(0.0, 0.5, t));
	c = mix(c, g_zenith, smoothstep(0.38, 0.95, t));
	float s = max(dot(d, g_sun_dir), 0.0);
	// clamped: a hair below 0 is not a number once pow() has had it, and the bloom would spread it over the picture
	float side = sat(0.5 + 0.5 * dot(normalize(d.xz + 1e-4), normalize(g_sun_dir.xz + 1e-4)));
	c += g_glow * (pow(max(side, 0.0), 4.0) * exp(-e * 6.0) * 0.5 + pow(max(s, 0.0), 9.0) * 0.3 + pow(max(s, 0.0), 120.0) * 0.7 * peak);
	return c;
}
vec3 haze_col(vec3 d) { return sky_base(normalize(vec3(d.x, max(d.y, 0.025), d.z)), 0.25); }

vec2 pano_uv(vec3 d) { return vec2(atan(d.x, d.z) / (2.0 * PI) + 0.5, sqrt(sat(d.y))); }
vec4 pano(vec2 uv) {
	vec4 c = vec4(0.0);
#ifndef PAINTING_CLOUDS
	uv.y = clamp(uv.y, 0.003, 0.997) / 3.0;
	if (g_clouds_w.x > 0.001) c += g_clouds_w.x * textureLod(g_clouds, uv, 0.0);
	if (g_clouds_w.y > 0.001) c += g_clouds_w.y * textureLod(g_clouds, uv + vec2(0.0, 1.0 / 3.0), 0.0);
	if (g_clouds_w.z > 0.001) c += g_clouds_w.z * textureLod(g_clouds, uv + vec2(0.0, 2.0 / 3.0), 0.0);
#endif
	return c;
}
// premultiplied cloud colour and how much sky shows through
vec4 clouds(vec3 d) { return pano(pano_uv(d)); }
vec4 clouds_soft(vec3 d, float r) {
	vec2 uv = pano_uv(d);
	vec4 c = vec4(0.0);
	for (int i = 0; i < 5; i++) {
		float a = float(i) * 2.39996;
		vec2 q = uv + vec2(cos(a), sin(a) * 2.0) * r * sqrt(float(i) / 5.0);
		c += pano(q);
	}
	return c * 0.2;
}
vec3 sky_seen(vec3 d, float rough) {
	d.y = abs(d.y);
	d = normalize(d);
	vec4 c = clouds_soft(d, 0.004 + rough * 0.05);
	return c.rgb + c.a * sky_base(d, 0.3 * (1.0 - rough));
}
// the same with the clouds looked up once instead of five times: for leaves, which shine little and each its own way
vec3 sky_glimpsed(vec3 d, float rough) {
	d.y = abs(d.y);
	d = normalize(d);
	vec4 c = clouds(d);
	return c.rgb + c.a * sky_base(d, 0.3 * (1.0 - rough));
}

// length of the view ray that lies inside the glass dome
float inside_len(vec3 ro, vec3 rd, float d) {
	float b = dot(ro, rd);
	float c = dot(ro, ro) - g_sky.y * g_sky.y;
	float h = b * b - c;
	if (h <= 0.0) return c <= 0.0 ? d : 0.0;
	h = sqrt(h);
	return max(min(d, -b + h) - max(-b - h, 0.0), 0.0);
}

// what to write to FOG. giant: 0 for anything in this world, 1 for the shapes beyond the glass
vec4 haze_at(vec3 eye, vec3 pos, float giant) {
	vec3 rel = pos - eye;
	float dn = max(length(rel), 1e-3);
	vec3 rd = rel / dn;
	float d = giant > 0.5 ? inside_len(eye, rd, dn) : dn;
	float y0 = eye.y - g_sky.w;
	float y1 = y0 + rd.y * d;
	float H = max(g_haze.z, 0.5);
	float a = abs(y1 - y0) / H;
	float layer = exp(-max(min(y0, y1), 0.0) / H) * (a > 1e-3 ? (1.0 - exp(-a)) / a : 1.0);
	float tau = d * (g_haze.x + g_haze.y * layer);
	vec3 veil = haze_col(rd);
	if (giant > 0.5) {
		float far = g_haze.w * (0.35 + dn / 2600.0);
		vec3 s = normalize(vec3(rd.x, max(rd.y, 0.01), rd.z));
		vec4 cl = clouds_soft(s, 0.01);
		veil = mix(veil, cl.rgb + cl.a * sky_base(s, 0.2), min(1.0, 0.55 + far * 0.12));
		tau += far;
	}
	return vec4(veil, 1.0 - exp(-tau));
}

// light from the whole sky on a surface facing n, already divided by pi the way Godot expects
vec3 sky_light(vec3 n) {
	vec3 c = mix(g_amb_side, g_amb_up, smoothstep(-0.15, 1.0, n.y));
	c = mix(g_amb_down, c, smoothstep(-0.9, 0.25, n.y));
	float side = dot(normalize(n + vec3(0.0, 1e-4, 0.0)).xz, normalize(g_sun_dir.xz + 1e-4));
	return (c + g_glow * 0.22 * sat(side) * (1.0 - abs(n.y))) / PI;
}

vec2 land_uv(vec2 p) { return ((p / g_land.x + 0.5) * (g_land.y - 1.0) + 0.5) / g_land.y; }

// hills and drifting clouds between this point and the sun
float far_sun(vec3 p) {
	vec2 uv = land_uv(p.xz);
	float top = textureLod(g_shade, uv, 0.0).r * g_land.w + g_land.z;
	float hill = smoothstep(top - 2.5, top + 2.5, p.y + 1.2);
	if (g_weather.w <= 0.0 || hill <= 0.0) return hill;     // no clouds that cast shadows, or no sun they could take
	vec2 q = p.xz + g_sun_dir.xz / max(g_sun_dir.y, 0.15) * (120.0 - p.y);
	float c = textureLod(g_noise, q * 0.00085 + TIME * vec2(0.0011, 0.0005), 0.0).r * 0.7 + textureLod(g_noise, q * 0.0031 - TIME * 0.0007, 0.0).g * 0.3;
	return hill * (1.0 - g_weather.w * smoothstep(0.50, 0.66, c));
}

// The Hush takes the colour out of a place; kindled light brings it back in a widening ring.
float hush_at(vec2 p) {
	float h = textureLod(g_hush, p / g_land.x + 0.5, 0.0).r;
	if (h <= 0.24) return 0.0;       // the grain frays its edge by 0.11 at most: nothing to look up before and behind that
	if (h >= 0.73) return 1.0;
	float grain = textureLod(g_noise, p * 0.05, 0.0).r - 0.5;
	return smoothstep(0.35, 0.62, h + grain * 0.22);
}
vec3 hushed(vec3 c, vec2 p) {
	float k = hush_at(p);
	if (k <= 0.0) return c;
	return mix(c, vec3(luma(c)) * vec3(0.50, 0.53, 0.60), k * 0.96);
}
vec3 wave_glow(vec3 p) {
	if (g_wave.w <= 0.001) return vec3(0.0);
	float r = length(p.xz - g_wave.xy);
	float off = (r - g_wave.z) / (2.0 + g_wave.z * 0.05);
	float band = exp(-off * off);
	return vec3(1.0, 0.72, 0.38) * band * g_wave.w;
}
