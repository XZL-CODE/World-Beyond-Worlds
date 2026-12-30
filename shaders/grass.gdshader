// Grass and flowers. One mesh holds the blades of a 12 m square as bare roots; everything else happens here.
// VERTEX.xz root inside the square, UV side -1..1 and height 0..1, UV2 rank 0..1 (high ranks thin out first) and chance, COLOR chances
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"

global uniform vec3 g_eye;
global uniform vec4 g_feet;               // the traveller pushes the grass aside: place, radius
uniform vec2 u_blade = vec2(0.36, 0.011); // height, half width near the eye
uniform float u_amount = 1.0;             // how much of it there is, see Quality
uniform float u_near = 7.0;               // where they start to thin out
uniform float u_reach = 92.0;             // where the last ones go
uniform float u_lean = 0.32;
uniform vec3 u_tip = vec3(1.45, 1.38, 1.15);
uniform bool u_flowers = false;
uniform vec3 u_petal_a = vec3(0.80, 0.78, 0.72);
uniform vec3 u_petal_b = vec3(0.72, 0.62, 0.26);
uniform vec3 u_petal_c = vec3(0.34, 0.30, 0.62);

varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_col;
varying float v_ao;

void vertex() {
	vec2 cell = MODEL_MATRIX[3].xz;
	vec2 l = (VERTEX.xz - cell) - 6.0;
	float h = hash12(cell * 0.0371);
	if (h > 0.5) l = vec2(-l.y, l.x);
	if (fract(h * 2.0) > 0.5) l = -l;
	vec2 root = cell + 6.0 + l;
	float d = distance(g_eye.xz, root);
	// thin out with distance, and let the rest grow wider so the meadow keeps its weight
	float share = min(1.0, u_amount * pow(max(u_near / max(d, u_near), 0.0), 1.35)) * smoothstep(u_reach, u_reach * 0.72, d);
	// most blades of a square are thinned out: they are seen to be so before anything is looked up, and shrink to a point
	v_pos = vec3(root.x, 0.0, root.y);
	VERTEX = v_pos;
	if (u_flowers ? d < 46.0 : share + 0.5 * max(share * 0.18, 0.004) > UV2.x) {
		vec4 m = textureLod(g_mask, root / g_land.x + 0.5, 0.0);
		float y = land_y(root);
		vec3 n = land_normal(root, d * 0.4);
		float mid = textureLod(g_noise, root * 0.061, 0.0).r;
		float lush = smoothstep(0.05, 0.42, m.g) * smoothstep(0.62, 0.28, m.r) * smoothstep(0.76, 0.87, n.y) * smoothstep(1.0, 2.1, y - g_sky.w + (mid - 0.5) * 0.9);
		float stay = clamp((share * lush - UV2.x) / max(share * 0.18, 0.004) + 0.5, 0.0, 1.0);
		// right before the lens every blade shrinks away
		float clear = smoothstep(0.7, 2.0, distance(g_eye, vec3(root.x, y + 0.6 * u_blade.x, root.y)));
		stay *= clear;
		float wide = u_blade.y * pow(max(max(d, u_near) / u_near, 0.0), 0.74);
		if ((u_flowers ? lush * clear : stay) > 0.0) {
			float side = UV.x;
			float t = UV.y;
			vec4 r = COLOR;
			float tall = u_blade.x * mix(0.55, 1.3, r.x) * (0.55 + 0.6 * m.g) * (0.75 + 0.6 * textureLod(g_noise, root * 0.173, 0.0).g) * stay;
			float yaw = r.y * 6.2831853;
			vec2 face = vec2(cos(yaw), sin(yaw));
			vec2 look = normalize(root - g_eye.xz + 1e-3);
			vec2 across = normalize(mix(vec2(-face.y, face.x), vec2(-look.y, look.x) * (dot(vec2(-face.y, face.x), vec2(-look.y, look.x)) < 0.0 ? -1.0 : 1.0), 0.45));

			float gust = textureLod(g_noise, root * 0.011 - TIME * vec2(0.010, 0.004) * (0.4 + g_weather.x), 0.0).r;
			float flutter = sin(TIME * (3.0 + 2.5 * r.z) + dot(root, vec2(1.7, 1.1)) + r.w * 6.0);
			vec2 bend = face * u_lean * (0.4 + r.z) + vec2(0.86, 0.36) * g_weather.x * (0.18 + 1.5 * smoothstep(0.42, 0.85, gust)) + face.yx * flutter * 0.10 * (0.2 + g_weather.x);
			vec3 off = vec3(root.x, y, root.y) - g_feet.xyz;
			float press = smoothstep(g_feet.w, 0.0, length(off));
			bend += normalize(off.xz + 1e-3) * press * 1.6;
			float curve = dot(bend, bend);

			vec3 p = vec3(root.x, y - 0.03, root.y);
			vec3 stem = vec3(bend.x * t * t, t * (1.0 - 0.28 * min(curve, 2.0) * t) * (1.0 - 0.6 * press), bend.y * t * t) * tall;
			v_n = normalize(mix(n, normalize(vec3(face.x, 0.55, face.y)), 0.30) + vec3(bend.x, 0.0, bend.y) * 0.25 * t);
			vec3 base = turf_col(root, m.g);
			v_col = base * mix(vec3(0.62), u_tip * (0.82 + 0.4 * r.w), t);
			v_ao = mix(0.42, 1.0, smoothstep(0.0, 0.65, t + smoothstep(12.0, 60.0, d) * 0.5));
			if (u_flowers) {
				// a head on a stem, in drifts of one kind
				float patch_a = textureLod(g_noise, root * 0.0231 + 0.3, 0.0).g;
				float patch_b = textureLod(g_noise, root * 0.0173 + 0.7, 0.0).r;
				float there = smoothstep(0.56, 0.70, patch_a) * lush * step(r.w, 0.25 + 0.9 * smoothstep(0.55, 0.8, patch_a)) * smoothstep(46.0, 34.0, d) * clear;
				tall = u_blade.x * mix(0.8, 1.45, r.x) * (0.7 + 0.5 * m.g) * there;
				stem = vec3(bend.x * 0.55, 1.0, bend.y * 0.55) * tall * min(t, 1.0);
				p += stem;
				if (t > 1.0) {
					// petals: UV.x is the angle, UV.y - 1 the distance from the heart
					float a = side * 3.14159265;
					float q = (t - 1.0) * mix(0.026, 0.046, r.z) * (1.0 + d * 0.035) * step(0.01, there);
					vec3 up = normalize(vec3(bend.x * 0.5 + (r.y - 0.5) * 0.7, 1.0, bend.y * 0.5 + (r.z - 0.5) * 0.7));
					vec3 e = normalize(cross(up, vec3(0.13, 0.0, 0.99)));
					p += (e * cos(a) + cross(up, e) * sin(a) + up * 0.35) * q;
					v_n = normalize(up + vec3(0.0, 0.6, 0.0));
					vec3 petal = patch_b < 0.46 ? u_petal_a : patch_b < 0.60 ? u_petal_b : u_petal_c;
					v_col = petal * (q > 0.0 ? 1.0 : 0.55) * (0.85 + 0.3 * r.y);
					v_ao = 1.0;
				} else {
					p += vec3(across.x, 0.0, across.y) * side * 0.004 * (1.0 + d * 0.05) * step(0.01, there);
					v_col = base * 0.9;
				}
			} else {
				p += stem + vec3(across.x, 0.0, across.y) * side * wide * (1.0 - t * 0.92) * (0.75 + 0.5 * r.w) * stay;
			}
			v_col = mix(v_col, vec3(0.80, 0.84, 0.90), g_weather.z * smoothstep(0.25, 0.9, t) * 0.8);
			v_pos = p;
			VERTEX = p;
			NORMAL = v_n;
		}
	}
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 p = v_pos;
	ALBEDO = hushed(v_col * (1.0 - 0.3 * g_weather.y), p.xz);
	ROUGHNESS = 0.7 - 0.25 * g_weather.y;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = v_ao;
	v_irr = sky_light(n);
	v_rad = sky_light(n);
	EMISSION = wave_glow(p) * (0.12 + v_col);
	FOG = haze_at(CAMERA_POSITION_WORLD, p, 0.0);
	v_sun = far_sun(p) * mix(0.55, 1.0, v_ao);
	v_trans = 0.65;
	BASK
}
WBW_LIGHT
