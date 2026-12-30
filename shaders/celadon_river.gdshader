// Running water on a ribbon: clear and combed by the current where it is level, torn into white threads where it falls.
// UV: metres across and along. Colour r: how steep, g: 0 in the middle, 1 at the edge, b: metres fallen / 40, a: 1 at the foot of a fall.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_draw_never, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/water.gdshaderinc"
uniform float u_speed = 1.6;
uniform float u_veil = 0.0;            // 1: the thinner sheet in front, which lets the one behind be seen
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	float steep = COLOR.r * COLOR.r;
	VERTEX += NORMAL * steep * 0.35 * sin(UV.x * 1.7 + UV.y * 0.5 - TIME * 5.0) * (1.0 - COLOR.g);
	v_pos = VERTEX;
	v_n = NORMAL;
}

// ripples carried along: two copies that take turns, so the pattern never stretches
vec2 carried(vec2 q, float speed, float d) {
	float t = TIME * speed * 0.25;
	float a = fract(t), b = fract(t + 0.5);
	vec2 s = ripples(q - vec2(0.0, a * 4.0), d) * (1.0 - abs(a * 2.0 - 1.0)) + ripples(q + 3.3 - vec2(0.0, b * 4.0), d) * (1.0 - abs(b * 2.0 - 1.0));
	return s;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = v_pos;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	float fall = smoothstep(0.30, 0.75, COLOR.r);
	float quick = smoothstep(0.02, 0.35, COLOR.r);
	vec3 n0 = normalize(v_n);
	vec2 s = carried(UV * vec2(1.0, 0.55), u_speed * (1.0 + quick), d) * mix(0.30, 0.9, quick);
	vec3 n = normalize(n0 + vec3(-s.x, 0.0, -s.y) * (1.0 - 0.6 * fall));
	if (dot(n, rd) > 0.0) n = -n;

	vec2 uv = SCREEN_UV + s * 0.02 / max(1.0, d * 0.15);
	float zw = -VERTEX.z;
	float zt = view_z(uv, INV_PROJECTION_MATRIX);
	if (zt < zw) {
		uv = SCREEN_UV;
		zt = view_z(uv, INV_PROJECTION_MATRIX);
	}
	float thick = max(d * (zt / zw - 1.0), 0.0);
	vec3 below = textureLod(u_screen, uv, 0.0).rgb;
	float lit = far_sun(p);
	vec3 light = g_sun_col * lit * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 body = below * exp(-g_sea_clear * thick * 1.3) + g_sea_deep * 1.4 * light * (1.0 - exp(-thick * 0.8));
	vec3 r = reflect(rd, n);
	r.y = abs(r.y) + 0.002;
	vec3 sky = sky_seen(r, 0.25);
	float F = 0.02 + 0.98 * pow(max(1.0 - max(abs(dot(n, rd)), 0.02), 0.0), 5.0) * 0.8;
	vec3 col = mix(body, sky, F);

	// falling water. Its pattern is drawn over the time since the lip, not over metres: so it speeds up and stretches by itself
	float drop_ = COLOR.b * 40.0;
	float since = sqrt(drop_ * 0.204);
	float torn = smoothstep(1.0, 20.0, drop_);
	float x = UV.x + (texture(g_noise, vec2(UV.x * 0.06, (since - TIME) * 0.07)).r - 0.5) * (0.4 + 1.8 * torn);
	float bundle = texture(g_noise, vec2(x * 0.105, (since - TIME * 0.9) * 0.10)).r;
	float strand = texture(g_noise, vec2(x * 0.47 + 0.3, (since - TIME) * 0.16)).g;
	float fine = texture(g_noise, vec2(x * 1.55, (since - TIME * 1.05) * 0.34)).r;
	float spray = texture(g_noise, vec2(x * 1.2, UV.y * 0.16 - TIME * 2.2)).b;
	float sheet = bundle * 0.50 + strand * 0.34 + fine * 0.26 + (spray - 0.5) * 0.30 * torn;
	float border = 0.62 * pow(max(COLOR.g, 0.0), 3.0) * (0.35 + 0.65 * torn);
	float cover = smoothstep(0.30, 0.58, sheet + 0.20 * (1.0 - torn) - 0.09 * torn - border - 0.06 * u_veil);
	float white = smoothstep(0.44, 0.80, sheet + 0.10 * fine - border * 0.5);

	// level water: long streaks that fade behind a fall, a rim against every stone
	float lace = smoothstep(0.52, 0.80, texture(g_noise, vec2(UV.x * 0.30, UV.y * 0.085 - TIME * u_speed * 0.085)).b * 0.7 + texture(g_noise, vec2(UV.x * 0.11, UV.y * 0.03 - TIME * u_speed * 0.03)).g * 0.45);
	float boil = smoothstep(0.75 - 0.6 * COLOR.a, 1.05 - 0.6 * COLOR.a, texture(g_noise, UV * 0.13 - vec2(0.0, TIME * 0.05)).r * 0.6 + texture(g_noise, UV * 0.41 + vec2(0.0, -TIME * 0.16)).g * 0.5);
	float edge = smoothstep(0.30, 0.0, thick) * smoothstep(80.0, 20.0, d);
	float foam = sat(lace * (0.10 + 0.9 * quick) + edge * 0.45 * (0.3 + lace) + boil * smoothstep(0.03, 0.4, COLOR.a) + smoothstep(0.86, 1.0, COLOR.a) * (0.45 + boil));
	vec3 bright = (light * 0.75 + sky_light(vec3(0.0, 0.3, 0.0)) * PI * 0.5) / PI;
	col = mix(col, vec3(0.70, 0.76, 0.75) * bright, foam * 0.8);
	vec4 air = haze_at(eye, p, 0.0);
	vec3 thread = mix(mix(vec3(0.30, 0.44, 0.40), vec3(0.84, 0.88, 0.86), white) * bright, air.rgb, air.a);
	// behind the threads the rock is wet. The haze in front of it is in the picture already, and does not get any darker
	float wet = mix(1.0, 0.58, smoothstep(1.0, 0.6, COLOR.g));
	vec3 rock = textureLod(u_screen, SCREEN_UV, 0.0).rgb * wet + air.rgb * air.a * (1.0 - wet);
	float thick_ = cover * mix(0.62, 0.97, white);
	if (u_veil < 0.5) thread = mix(rock, thread, thick_);
	col = mix(mix(col, air.rgb, air.a), thread, fall);
	float show = mix(smoothstep(0.0, 0.14, thick), 1.0, fall);
	col = mix(textureLod(u_screen, SCREEN_UV, 0.0).rgb, col, show);

	col = mix(col, vec3(luma(col)) * vec3(0.62, 0.66, 0.74), hush_at(p.xz) * 0.92);
	ALPHA = mix(1.0, thick_ * fall, u_veil);
	ALBEDO = vec3(0.0);
	EMISSION = col + wave_glow(p) * 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(0.16, 0.8, max(foam, fall));
	SPECULAR = 0.5 * show * (1.0 - fall) * (1.0 - air.a);
	v_irr = vec3(0.0);
	v_rad = vec3(0.0);
	v_sun = lit;
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
