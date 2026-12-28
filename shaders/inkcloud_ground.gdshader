// The land of Inkcloud Heights: the same grid and height map as ground.gdshader, painted instead of weathered.
shader_type spatial;
render_mode cull_back, world_vertex_coords;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/inkcloud_brush.gdshaderinc"

global uniform vec3 g_eye;
uniform float u_reach = 56.0;   // where the finest level hands over; each next level doubles it
varying vec3 v_pos;

void vertex() {
	// the grid is one chunk, 0..1; its height is the depth of the skirt. UV: cells per side, level
	float side = MODEL_MATRIX[0].x;
	vec2 origin = MODEL_MATRIX[3].xz;
	float skirt = VERTEX.y;
	vec2 g = round((VERTEX.xz - origin) / side * UV.x);
	float reach = u_reach * exp2(UV.y);
	g -= fract(g * 0.5) * 2.0 * smoothstep(reach * 0.70, reach * 0.97, distance(g_eye.xz, origin + side * 0.5));
	vec2 p = origin + g * side / UV.x;
	vec3 n = land_normal(p, 0.0);
	vec3 q = vec3(p.x, land_y(p), p.y);
	float crag = smoothstep(0.70, 0.48, n.y) * (1.0 - smoothstep(60.0, 105.0, distance(g_eye, q)));
	if (crag > 0.0) {
		vec3 w = tri_w(n);
		float c = textureLod(g_rock, q.zy * 0.11, 2.0).g * w.x + textureLod(g_rock, q.xz * 0.11, 2.0).g * w.y + textureLod(g_rock, q.xy * 0.11, 2.0).g * w.z;
		q += n * (c - 0.62) * 2.1 * crag;
	}
	v_pos = q;
	VERTEX = q + vec3(0.0, skirt, 0.0);
	NORMAL = n;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 n = land_normal(p.xz, d);
	vec4 m = land_mask(p.xz);
	vec3 nn;
	float cav;
	vec3 c = ink_rock(p, n, d, m.a, nn, cav);
	float mid = texture(g_noise, p.xz * 0.061).r;
	float fine = texture(g_noise, p.xz * 0.71).g;
	float blot = texture(g_noise, p.xz * 0.19).g;

	// moss: a wet wash with a hard dark rim where the ink dried
	float moss = smoothstep(0.68, 0.82, n.y) * smoothstep(0.12, 0.62, m.g + (blot - 0.5) * 0.9 + (mid - 0.5) * 0.5);
	float rim = smoothstep(0.05, 0.45, moss) * (1.0 - smoothstep(0.55, 0.95, moss));
	c = mix(c, turf_col(p.xz, m.g) * (0.62 + 0.5 * fine) * (1.0 - 0.35 * rim), moss * 0.9);
	// ways and places where people stand: hardly touched paper, a few dabs
	float worn = smoothstep(0.22, 0.72, m.r + (fine - 0.5) * 0.35 + (blot - 0.5) * 0.35) * smoothstep(0.52, 0.72, n.y);
	vec3 path = mix(g_path_a, g_path_b, mid) * (1.0 - 0.45 * smoothstep(0.56, 0.70, dabbed(p.xz * 1.3)));
	c = mix(c, path, worn * 0.92);

	float wet = g_weather.y * 0.5 * (0.6 + 0.4 * worn);
	c *= 1.0 - 0.4 * wet;
	vec3 s = normalize(n + nn * mix(1.0, 0.25, max(moss, worn)));
	ALBEDO = on_paper(c, p.xz);
	ROUGHNESS = mix(0.95, 0.35, wet);
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	AO = m.a * mix(0.6 + 0.4 * cav, 1.0, max(moss, worn));
	IRRADIANCE = vec4(sky_light(s), 1.0);
	RADIANCE = vec4(sky_light(s) * PI * 0.6, 1.0);
	EMISSION = wave_glow(p) * (0.12 + c);
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.0;
}
WBW_LIGHT
