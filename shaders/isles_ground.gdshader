// The land of the Drifting Isles: the shared ground, see ground.gdshader, but its beaches are combed sand, damp near the water,
// with shell in it, and nothing of the rock below shows through.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/wet.gdshaderinc"

global uniform vec3 g_eye;
uniform float u_reach = 56.0;   // where the finest level hands over; each next level doubles it
uniform float u_crag = 1.0;     // how far steep ground is broken up
varying vec3 v_pos;

void vertex() {
	// the grid is one chunk, 0..1; its height is the depth of the skirt. UV: cells per side, level
	float side = MODEL_MATRIX[0].x;
	vec2 origin = MODEL_MATRIX[3].xz;
	float skirt = VERTEX.y;
	vec2 at = (VERTEX.xz - origin) / side;
	vec2 g = round(at * UV.x);
	float reach = u_reach * exp2(UV.y);
	float far = distance(g_eye.xz, origin + side * 0.5);
	float morph = smoothstep(reach * 0.70, reach * 0.97, far);
	g -= fract(g * 0.5) * 2.0 * morph;
	vec2 p = origin + g * side / UV.x;
	p *= min(1.0, g_sky.y / max(length(p), 1.0));      // the land is square, the glass is round: no corner sticks out
	float y = land_y(p);
	vec3 n = land_normal(p, 0.0);
	vec3 q = vec3(p.x, y, p.y);
	// not right before the eye: the camera keeps clear of the ground, not of what is broken out of it
	float crag = u_crag * smoothstep(0.76, 0.52, n.y) * (1.0 - smoothstep(60.0, 105.0, distance(g_eye, q))) * smoothstep(0.5, 3.0, distance(g_eye, q)) * smoothstep(-2.0, 1.0, y - g_sky.w);
	if (crag > 0.0) {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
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
	vec4 m = land_mask(p.xz);
	float up = p.y - g_sky.w;
	vec3 nn;
	float cav;
	vec3 rock = rock_from(p, n, tri_w_on(n, land_face(VERTEX, INV_VIEW_MATRIX)), d, nn, cav);
	float big = texture(g_noise, p.xz * 0.0113).g;
	float mid = texture(g_noise, p.xz * 0.061).r;
	float fine = texture(g_noise, p.xz * 0.71).g;

	float turf = smoothstep(0.70, 0.84, n.y + (cav - 0.5) * 0.2 + (mid - 0.5) * 0.18);
	turf *= smoothstep(0.75, 1.9, up + (mid - 0.5) * 0.9) * smoothstep(0.03, 0.30, m.g + (fine - 0.5) * 0.15);
	vec3 grass = turf_col(p.xz, m.g) * (0.62 + 0.55 * fine) * mix(0.72, 1.0, smoothstep(8.0, 70.0, d));

	float worn = smoothstep(0.25, 0.75, m.r + (fine - 0.5) * 0.45);
	vec3 path = mix(g_path_a, g_path_b, fine) * (0.72 + 0.45 * mid);
	vec3 c = mix(rock, grass, turf);
	float soft = max(turf * 0.85, worn * 0.8);
	c = mix(c, path, worn * smoothstep(0.55, 0.75, n.y));

	float drift = smoothstep(0.25, 0.7, m.b + (mid - 0.5) * 0.4 + (cav - 0.5) * 0.3) * smoothstep(0.58, 0.80, n.y);
	float beach = max(drift, 0.75 * smoothstep(0.66, 0.84, n.y) * smoothstep(1.3, 0.35, up + (mid - 0.5) * 0.7));
	beach *= 1.0 - turf;
	float peb = texture(g_noise, p.xz * 0.93).b;
	vec3 sand = mix(g_sand_a, g_sand_b, smoothstep(0.1, 0.65, peb * 0.3 + fine * 0.3 + big * 0.5)) * (0.86 + 0.30 * mid);
	// what the wind and the tide have combed: long soft crests, deeper in some places than in others
	vec2 q = p.xz + 5.0 * vec2(texture(g_noise, p.xz * 0.021).r, texture(g_noise, p.xz * 0.019 + 0.4).g);
	float w = q.x * 2.3 + q.y * 7.6 + 6.0 * mid;
	float comb = smoothstep(70.0, 14.0, d) * smoothstep(0.38, 0.62, texture(g_noise, p.xz * 0.027 + 0.2).b) * (1.0 - worn);
	sand *= 1.0 + 0.09 * sin(w) * comb;
	vec3 soft_n = vec3(0.29, 0.0, 0.96) * cos(w) * 0.09 * comb + vec3(mid - 0.5, 0.0, texture(g_noise, p.xz * 0.061 + 0.5).g - 0.5) * 0.14;
	sand *= mix(0.74, 1.06, smoothstep(0.15, 0.80, up + (mid - 0.5) * 0.6));
	float shell = smoothstep(0.70, 0.78, texture(g_noise, p.xz * 2.7).b) * smoothstep(0.50, 0.66, texture(g_noise, p.xz * 0.13 + 0.6).r) * smoothstep(26.0, 9.0, d);
	sand = mix(sand, vec3(0.62, 0.59, 0.53), shell * 0.7);
	c = mix(c, sand, beach * (1.0 - worn * 0.6));
	soft = max(soft, beach * 0.9);

	float deep = smoothstep(-0.4, -3.0, up);
	vec3 bed = mix(g_bed_a, g_bed_b, smoothstep(0.35, 0.6, mid * 0.5 + big * 0.5));
	c = mix(c, bed * (0.7 + 0.5 * fine), deep * smoothstep(0.55, 0.85, n.y) * 0.85);

	vec3 s = normalize(n + mix(nn * mix(1.0, 0.16, soft), soft_n, beach));
	float wet = max(g_weather.y * 0.5 * (0.6 + 0.4 * worn), smoothstep(0.42, -0.05, up + (mid - 0.5) * 0.35));
	c *= 1.0 - 0.5 * wet;
	float rough = mix(0.9, 0.3, wet * 0.85);
	c = snow_on(c, s, n, p, 0.06, rough);
	// wind running through the meadow
	float gust = texture(g_noise, p.xz * 0.011 - TIME * vec2(0.010, 0.004) * (0.4 + g_weather.x)).r;
	c *= 1.0 + turf * g_weather.x * 0.5 * smoothstep(0.45, 0.8, gust);

	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	AO = m.a * mix(0.45 + 0.6 * cav, 1.0, soft);
	v_irr = sky_light(s);
	v_rad = sky_light(s) * PI * 0.6;
	EMISSION = wave_glow(p) * (0.12 + c) + c * water_light(p, s) / PI;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p) * under_light(p);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
