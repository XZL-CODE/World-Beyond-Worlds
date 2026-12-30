// The land of Inkcloud Heights: the same grid and height map as ground.gdshader, painted instead of weathered.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/inkcloud_brush.gdshaderinc"

global uniform vec3 g_eye;
uniform float u_reach = 56.0;   // where the finest level hands over; each next level doubles it
varying vec3 v_pos;
varying float v_sun;

void vertex() {
	// the grid is one chunk, 0..1; its height is the depth of the skirt. UV: cells per side, level
	float side = MODEL_MATRIX[0].x;
	vec2 origin = MODEL_MATRIX[3].xz;
	float skirt = VERTEX.y;
	vec2 at = (VERTEX.xz - origin) / side;
	vec2 g = round(at * UV.x);
	float reach = u_reach * exp2(UV.y);
	g -= fract(g * 0.5) * 2.0 * smoothstep(reach * 0.70, reach * 0.97, distance(g_eye.xz, origin + side * 0.5));
	vec2 p = origin + g * side / UV.x;
	vec3 n = land_normal(p, 0.0);
	vec3 q = vec3(p.x, land_y(p), p.y);
	// not right before the eye: the camera keeps clear of the ground, not of what is broken out of it
	float crag = smoothstep(0.70, 0.48, n.y) * (1.0 - smoothstep(60.0, 105.0, distance(g_eye, q))) * smoothstep(0.5, 3.0, distance(g_eye, q));
	if (crag > 0.0) {
		vec3 w = tri_w(n);
		float c = textureLod(g_rock, q.zy * 0.11, 2.0).g * w.x + textureLod(g_rock, q.xz * 0.11, 2.0).g * w.y + textureLod(g_rock, q.xy * 0.11, 2.0).g * w.z;
		q += n * (c - 0.62) * 2.1 * crag;
	}
	VERTEX = land_skirt(q, n, skirt, at);
	v_pos = mix(q, VERTEX, smoothstep(0.85, 0.6, n.y));
	NORMAL = n;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 n = land_normal(p.xz, d);
	vec3 whole = land_normal(p.xz, d + 1300.0);      // the lie of the slope, for the brush to follow
	vec4 m = land_mask(p.xz);
	Rock r = ink_rock(p, normalize(mix(whole, n, 0.35)), d, m.a);
	// where the crown breaks off, the brush stops and dwells
	const float STEP = 5.0;
	float brow = land_y(p.xz) - 0.25 * (land_y(p.xz + vec2(STEP, 0.0)) + land_y(p.xz - vec2(STEP, 0.0)) + land_y(p.xz + vec2(0.0, STEP)) + land_y(p.xz - vec2(0.0, STEP)));
	brow = smoothstep(0.7, 2.6, brow) * smoothstep(260.0, 90.0, d);
	float mid = texture(g_noise, p.xz * 0.061).r;
	float fine = texture(g_noise, p.xz * 0.71).g;
	float blot = texture(g_noise, p.xz * 0.19).g;

	// moss: one pale wet wash whose edge dried dark
	float moss = smoothstep(0.68, 0.82, n.y) * smoothstep(0.30, 0.42, m.g + (blot - 0.5) * 0.7 + (mid - 0.5) * 0.7);
	float rim = smoothstep(0.02, 0.30, moss) * (1.0 - smoothstep(0.35, 0.95, moss));
	r.pigment = mix(r.pigment, turf_col(p.xz, m.g) * 2.6, moss * 0.9);
	r.wash = mix(r.wash, max(r.wash * 0.7, 0.11 + 0.05 * fine), moss) + 0.05 * rim;
	// ways and places where people stand: paper nobody touched
	float worn = smoothstep(0.22, 0.72, m.r + (fine - 0.5) * 0.35 + (blot - 0.5) * 0.35) * smoothstep(0.52, 0.72, n.y);
	r.pigment = mix(r.pigment, mix(g_path_a, g_path_b, mid) * 1.4, worn);
	r.wash *= 1.0 - 0.9 * worn;
	r.strokes *= 1.0 - 0.75 * worn;
	// rain stands on the paper and lets the ink run
	float puddle = smoothstep(0.50, 0.60, mid * 0.65 + blot * 0.35) * smoothstep(0.80, 0.95, n.y) * g_weather.y;
	r.wash += 0.20 * puddle + 0.12 * puddle * (1.0 - smoothstep(0.60, 0.66, mid * 0.65 + blot * 0.35));
	// their edges are marked with a few touches of the brush tip
	float hem = 4.0 * worn * (1.0 - worn) * smoothstep(0.05, 0.3, m.r) * smoothstep(0.5, 0.62, mid);
	hem = max(hem, brow * smoothstep(0.42, 0.58, blot));
	vec4 tip = texture(u_strokes, p.xz / 3.4);
	r.strokes = max(r.strokes, laid(tip.b, 0.62 * hem, tip.a) * 0.9 * smoothstep(60.0, 20.0, d));

	float edge;
	float colour = pigment_at(p.xz, edge);
	ALBEDO = painted(r.pigment, colour, r.wash + 0.12 * edge, r.strokes);
	ALBEDO *= mix(vec3(1.0), vec3(0.965, 0.925, 0.850), smoothstep(0.35, 0.65, texture(g_noise, p.xz * 0.0123).r) * (1.0 - 0.6 * worn));      // tea-coloured size in the paper
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = wave_glow(p) * (0.12 + ALBEDO * 0.3);
	FOG = ink_haze(eye, p);
	v_sun = far_sun(p);
	EMISSION += g_horizon * (1.0 - SHADOW) * ALBEDO;
}
INK_LIGHT
