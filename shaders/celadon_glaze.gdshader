// The rim of the tray: hills thrown on a wheel. Celadon glaze, thick and green where it pooled, thin and brown on the lip, crackled.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

// distance to the nearest crack, 0..1
float crackle(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	vec2 to = vec2(0.0);
	float best = 9.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 r = g + 0.1 + 0.8 * hash22(c + g) - f;
		float d = dot(r, r);
		if (d < best) { best = d; to = r; }
	}
	float edge = 9.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 r = g + 0.1 + 0.8 * hash22(c + g) - f;
		if (dot(r - to, r - to) > 1e-4) edge = min(edge, dot(0.5 * (r + to), normalize(r - to)));
	}
	return edge;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = v_pos;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	n = normalize(n - rd * max(dot(n, rd), 0.0));      // turned right round, it would be dark specks along the edge one sees against the sand
	float big = texture(g_noise, UV * 0.0031).r;
	float pool = clamp(0.62 - 0.72 * UV.y / 80.0 + (big - 0.5) * 0.7, 0.0, 1.0);
	vec3 c = mix(vec3(0.470, 0.590, 0.490), vec3(0.205, 0.345, 0.275), pool);
	float lip = smoothstep(66.0, 74.0, UV.y);
	c = mix(c, vec3(0.330, 0.270, 0.200), lip * 0.55);
	vec2 q = UV + 2.5 * vec2(texture(g_noise, UV * 0.021).r, texture(g_noise, UV * 0.019 + 0.4).g);
	float px = max(length(fwidth(q)), 0.001);
	float a = crackle(q / 13.0) * 13.0;
	float b = crackle(q / 4.7 + 7.0) * 4.7;
	float line = smoothstep(0.17 + px, 0.03, a) * smoothstep(9.0, 1.5, px) + 0.55 * smoothstep(0.09 + px, 0.02, b) * smoothstep(2.4, 0.5, px);
	c *= 1.0 - 0.42 * sat(line);
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = 0.34;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	v_irr = sky_light(n);
	vec3 r = reflect(rd, n);
	v_rad = mix(g_amb_down * 0.4, sky_seen(r, 0.35), smoothstep(-0.2, 0.2, r.y));
	EMISSION = wave_glow(p) * (0.12 + c);
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
