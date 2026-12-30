// Flooded rice fields: a still mirror of the sky over mud, with rows of young rice where the bake planted them (b of the cover map).
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_draw_always, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/water.gdshaderinc"
uniform float u_fill = 4.0;     // how many sluices are open: 0 only the first terrace is flooded, 4 all of them
varying vec3 v_pos;
varying float v_full;

void vertex() {
	v_full = smoothstep(UV2.x - 0.3, UV2.x, u_fill);
	VERTEX.y -= 0.34 * (1.0 - v_full);
	v_pos = VERTEX;
	VERTEX.y += 0.34 * smoothstep(90.0, 170.0, distance(CAMERA_POSITION_WORLD, VERTEX));      // far off it lies over the coarse mesh of the banks, and fragment() cuts the true edge
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = v_pos;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	float dep = p.y - land_y(p.xz);
	if (dep > 1.0 || (dep < 0.0 && d > 90.0)) discard;
	float mid = texture(g_noise, p.xz * 0.061).r;
	float fine = texture(g_noise, p.xz * 0.71).g;

	vec2 sl = ripples(p.xz * 1.7, d) * (0.010 + 0.05 * g_weather.x * smoothstep(0.4, 0.75, texture(g_noise, p.xz * 0.02 - TIME * 0.02).r));
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	vec3 r = reflect(rd, n);
	r.y = abs(r.y) + 0.002;
	vec4 m = vec4(0.0);
	float look = first_look(FRAGCOORD.xy);
	if (d < 170.0) {
		vec3 rv = normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz);
		m = mirror(VERTEX, rv, look, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		m.a *= smoothstep(170.0, 120.0, d);
	}
	m = calm(m, FRAGCOORD.xy);
	vec3 sky = m.rgb;
	if (m.a < 1.0) sky = mix(sky_seen(r, 0.06), m.rgb, m.a);
	float lit = far_sun(p);
	vec3 light = g_sun_col * lit * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 mud = mix(g_sand_a, g_sand_b, mid) * vec3(0.62, 0.60, 0.52) * (0.6 + 0.5 * fine) * light / PI;
	float F = 0.05 + 0.95 * pow(max(1.0 - abs(dot(n, rd)), 0.0), 4.0);
	F = mix(F, 1.0, 0.30);
	vec3 col = mix(mud, sky, F * smoothstep(0.0, 0.10, dep));

	// from far off the young rice is a green breath over the mirror
	float rice = smoothstep(0.86, 0.96, land_mask(p.xz).b) * smoothstep(0.08, 0.2, dep);
	float slant = 1.0 - abs(rd.y);
	vec3 green = mix(g_grass_b, vec3(0.20, 0.33, 0.10), 0.7) * light / PI;
	col = mix(col, green, rice * smoothstep(24.0, 70.0, d) * mix(0.28, 0.62, slant * slant));

	col = mix(col, vec3(luma(col)) * vec3(0.62, 0.66, 0.74), hush_at(p.xz) * 0.92);
	ALBEDO = vec3(0.0);
	EMISSION = col + wave_glow(p) * 0.8;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.14;
	SPECULAR = 0.5;
	v_irr = vec3(0.0);
	v_rad = vec3(0.0);
	FOG = haze_at(eye, p, 0.0);
	v_sun = lit * smoothstep(0.0, 0.1, dep);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
