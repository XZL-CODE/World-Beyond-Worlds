// Old celadon: a deep sea-green glaze, pooled dark in the hollows and thin on the edges, crazed all over in two sizes of crack.
// Vertex colour as in lib/solid.gdshaderinc. CUSTOM0.x (wear): how far the crackle is stained.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
#include "../lib/rock.gdshaderinc"
#include "../lib/wet.gdshaderinc"
instance uniform vec4 i_tint : source_color = vec4(1.0);
varying vec3 v_pos;
varying vec3 v_n;
varying vec4 v_aux;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
	v_aux = CUSTOM0;
}

/// Distance to the nearest edge between cells, and a number for the cell.
vec2 cells(vec2 p) {
	vec2 g = floor(p), f = p - g, off = vec2(0.0), way = vec2(0.0);
	float best = 9.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 o = vec2(float(i), float(j)), r = o + hash22(g + o) - f;
		float q = dot(r, r);
		if (q < best) { best = q; way = r; off = o; }
	}
	float edge = 9.0;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 o = off + vec2(float(i), float(j)), r = o + hash22(g + o) - f;
		if (dot(way - r, way - r) > 1e-5) edge = min(edge, dot(0.5 * (way + r), normalize(r - way)));
	}
	return vec2(edge, hash12(g + off));
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	vec3 c = COLOR.rgb * COLOR.rgb * i_tint.rgb;
	float ao = COLOR.a;
	vec2 q = UV + (texture(g_noise, UV * 0.9).rg - 0.5) * 0.10;
	vec2 big = cells(q * 11.0), small = cells(q * 29.0 + 4.0);
	float w1 = fwidth(q.x * 11.0) + fwidth(q.y * 11.0), w2 = w1 * 29.0 / 11.0;
	float crack = (1.0 - smoothstep(0.006, 0.020 + w1 * 0.7, big.x)) * smoothstep(1.1, 0.2, w1);
	float hair = (1.0 - smoothstep(0.004, 0.022 + w2 * 0.7, small.x)) * smoothstep(0.9, 0.2, w2);
	float pool = texture(g_noise, UV * 0.35).r;
	c *= (0.80 + 0.40 * pool) * mix(0.55, 1.06, ao) * (0.96 + 0.08 * big.y);
	c = mix(c, vec3(0.085, 0.060, 0.035), max(crack * 0.40, hair * 0.20) * v_aux.x);
	float rough = 0.20;
	n = normalize(n + (texture(g_noise, UV * 1.3).rgb - 0.5) * 0.05);
	c = snow_on(c, n, n, p, 0.0, rough);
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao;
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(n);
	vec3 r = reflect(rd, n);
	v_rad = mix(g_amb_down * 0.3, sky_seen(r, rough), smoothstep(-0.3, 0.15, r.y));
	EMISSION = c * wave_glow(p) + wave_glow(p) * 0.12;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
