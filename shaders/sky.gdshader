// The sky itself: gradient, sun or moon, stars, and the cloud panorama painted by clouds.gdshader.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled;
#include "lib/air.gdshaderinc"
#include "lib/outer.gdshaderinc"
global uniform vec4 g_rock_mix;  // z: whether this world lies in a sea
uniform float u_band = 1.0;     // the river of stars
uniform float u_outer = 0.0;    // how far under this world's water lies the water it floats in, which one sees over the rim from high up; 0: none
uniform float u_sands = 0.0;    // the same for the sand on which it stands
varying vec3 v_dir;

void vertex() {
	v_dir = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

vec3 starfield(vec3 d) {
	vec3 k = abs(d);
	vec2 uv = k.x > k.y && k.x > k.z ? d.yz / k.x : (k.y > k.z ? d.xz / k.y : d.xy / k.z);
	uv += dot(sign(d) * step(max(k.yzx, k.zxy), k), vec3(17.0, 31.0, 53.0));
	vec3 c = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = uv * (i == 0 ? 34.0 : 78.0);
		vec2 id = floor(q);
		vec2 r = hash22(id + float(i) * 71.0);
		float b = pow(hash12(id + 3.7 + float(i) * 9.0), i == 0 ? 9.0 : 6.0);
		float l = length(fract(q) - 0.2 - 0.6 * r);
		float tw = 0.75 + 0.25 * sin(TIME * (1.0 + 3.0 * r.x) + r.y * 40.0);
		vec3 tint = mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.82, 0.62), r.x);
		c += tint * b * tw * smoothstep(0.10 + 0.07 * b, 0.0, l) * (i == 0 ? 2.6 : 0.9);
	}
	// the river: a band of dust and light across the sky
	vec3 pole = normalize(vec3(0.52, 0.42, 0.74));
	float off = dot(d, pole);
	vec3 a = normalize(cross(pole, vec3(0.0, 1.0, 0.0)));
	vec2 b2 = vec2(atan(dot(d, a), dot(d, cross(a, pole))), off);
	float dust = texture(g_noise, b2 * vec2(0.55, 1.3)).r * 0.6 + texture(g_noise, b2 * vec2(1.7, 3.9)).g * 0.4;
	float lane = exp(-off * off * 20.0) * smoothstep(0.26, 0.72, dust);
	float dark = exp(-(off + 0.03) * (off + 0.03) * 160.0) * smoothstep(0.42, 0.62, texture(g_noise, b2 * vec2(0.9, 2.2) + 0.3).g);
	c += u_band * lane * (1.0 - 0.8 * dark) * mix(vec3(0.10, 0.13, 0.24), vec3(0.26, 0.19, 0.20), smoothstep(0.5, 0.9, dust)) * 0.8;
	return c;
}

void fragment() {
	vec3 d = normalize(v_dir);
	vec3 dx = dFdx(v_dir), dy = dFdy(v_dir);
	vec3 c = sky_base(d, 1.0);
	float s = dot(d, g_sun_dir);
	if (g_sky.x > 0.001 && d.y > -0.02) c += starfield(d) * g_sky.x * smoothstep(-0.02, 0.22, d.y);
	if (g_sky.z > 0.5) {
		vec3 x = normalize(cross(g_sun_dir, vec3(0.0, 1.0, 0.0)));
		vec2 q = vec2(dot(d, x), dot(d, cross(x, g_sun_dir))) / 0.040;
		float r = length(q);
		if (s > 0.0 && r < 1.0) {
			float sea = texture(g_noise, q * 0.11 + 0.31).r * 0.65 + texture(g_noise, q * 0.31).g * 0.35;
			vec3 face = mix(vec3(0.95, 0.93, 0.84), vec3(0.50, 0.54, 0.60), smoothstep(0.42, 0.62, sea)) * (1.0 - 0.28 * r * r);
			c = mix(c, face * 0.95, smoothstep(1.0, 0.965, r));
		}
		c += vec3(0.16, 0.19, 0.24) * exp(-max(r - 1.0, 0.0) * 1.1) * step(0.0, s) * 0.35;
	} else {
		c += g_sun_col * 7.0 * smoothstep(0.99965, 0.99986, s);
	}
	vec4 cl = mix(clouds(d), vec4(0.0, 0.0, 0.0, 1.0), smoothstep(0.0, -0.015, d.y));      // their panorama ends at the horizon: its last row would hang down in streaks
	c = cl.rgb + cl.a * c;
	// under the horizon the sea takes over; keep it calm where the water has not been drawn. Behind the glass lies the sea of the next world
	if (d.y < 0.0) {
		vec3 below = haze_col(d) * 0.92;
		c = mix(c, below, smoothstep(0.0, -0.05, d.y));
		c = mix(c, below * 0.35 + g_mid * 0.30 + g_sea_deep, g_rock_mix.z * 0.55 * smoothstep(0.0, -0.006, d.y));
		if (u_outer > 0.0) c = mix(c, outer_water(v_dir, dx, dy, CAMERA_POSITION_WORLD, g_sky.w - u_outer).rgb, smoothstep(-0.004, -0.03, d.y));
		if (u_sands > 0.0) c = mix(c, outer_sand(v_dir, dx, dy, CAMERA_POSITION_WORLD, g_sky.w - u_sands), smoothstep(-0.004, -0.03, d.y));
	}
	ALBEDO = c;
}
