// Grass as a brush draws it: tufts of a few long bent lines with bare paper between them, dark at the root, gone to grey a few
// steps on. Grows from the same meshes as grass.gdshader (see there for what the vertices hold).
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/inkcloud_brush.gdshaderinc"

global uniform vec3 g_eye;
global uniform vec4 g_feet;               // the traveller pushes the grass aside: place, radius
uniform vec2 u_blade = vec2(0.36, 0.011); // height, half width near the eye
uniform float u_near = 7.0;               // where they start to thin out
uniform float u_reach = 92.0;             // where the last ones go
uniform float u_lean = 0.8;
uniform float u_amount = 1.0;             // how much of it there is, see Quality

varying vec3 v_pos;
varying float v_dark;
varying float v_sun;

void vertex() {
	vec2 cell = MODEL_MATRIX[3].xz;
	vec2 l = (VERTEX.xz - cell) - 6.0;
	float h = hash12(cell * 0.0371);
	if (h > 0.5) l = vec2(-l.y, l.x);
	if (fract(h * 2.0) > 0.5) l = -l;
	vec2 root = cell + 6.0 + l;
	// the blades of a tuft spring from one place
	vec2 bed = floor(root / 0.62);
	vec2 heart = (bed + 0.5 + (hash22(bed) - 0.5) * 0.8) * 0.62;
	vec2 off_heart = root - heart;
	float kept = step(hash12(bed + 17.0), 0.30);
	root = heart + off_heart * 0.42;
	float d = distance(g_eye.xz, root);
	float reach = u_reach * 0.62;
	float share = min(1.0, u_amount * pow(max(u_near / max(d, u_near), 0.0), 1.35)) * smoothstep(reach, reach * 0.6, d) * 0.85;
	// seven tufts of ten are bare paper, and most blades of the others are thinned out: all these shrink to a point before anything is looked up
	v_pos = vec3(root.x, 0.0, root.y);
	VERTEX = v_pos;
	if (kept > 0.0 && share + 0.5 * max(share * 0.18, 0.004) > UV2.x) {
		vec4 m = textureLod(g_mask, heart / g_land.x + 0.5, 0.0);
		vec3 n = land_normal(heart, d * 0.4);
		float mid = textureLod(g_noise, heart * 0.061, 0.0).r;
		float lush = smoothstep(0.10, 0.45, m.g + (mid - 0.5) * 0.5) * smoothstep(0.55, 0.25, m.r) * smoothstep(0.72, 0.85, n.y);
		lush = step(0.35 + 0.4 * hash12(bed + 9.0), lush) * kept;

		float stay = clamp((share - UV2.x) / max(share * 0.18, 0.004) + 0.5, 0.0, 1.0) * lush;
		float wide = u_blade.y * pow(max(max(d, u_near) / u_near, 0.0), 0.62);

		vec4 r = COLOR;
		float t = UV.y;
		float tall = u_blade.x * mix(0.5, 1.5, r.x * r.x) * (0.7 + 0.5 * hash12(bed + 3.0)) * stay;
		vec2 face = normalize(off_heart + (r.yz - 0.5) * 0.3 + 1e-3);
		vec2 look = normalize(root - g_eye.xz + 1e-3);
		vec2 across = vec2(-look.y, look.x);
		float gust = textureLod(g_noise, root * 0.011 - TIME * vec2(0.010, 0.004) * (0.4 + g_weather.x), 0.0).r;
		vec2 bend = face * u_lean * (0.35 + 1.1 * r.z) + vec2(0.86, 0.36) * g_weather.x * (0.18 + 1.3 * smoothstep(0.42, 0.85, gust));
		vec3 p = vec3(root.x, land_y(root) - 0.05, root.y);
		float press = smoothstep(g_feet.w, 0.0, length(p - g_feet.xyz));
		bend += normalize(p.xz - g_feet.xz + 1e-3) * press * 1.6;
		p += vec3(bend.x * t * t, t * (1.0 - 0.36 * min(dot(bend, bend), 2.0) * t) * (1.0 - 0.6 * press), bend.y * t * t) * tall;
		// the stroke swells after the start and runs out to a hair
		p += vec3(across.x, 0.0, across.y) * UV.x * wide * (0.34 + 2.2 * t) * (1.0 - t) * 1.5 * (0.6 + 0.8 * r.w) * stay;
		v_dark = mix(1.0, 0.45, t * 0.45 + r.w * 0.55) * mix(1.0, 0.45, smoothstep(6.0, 40.0, d));
		v_pos = p;
		VERTEX = p;
		NORMAL = n;
	}
}

void fragment() {
	vec3 p = v_pos;
	float edge;
	float colour = pigment_at(p.xz, edge);
	ALBEDO = painted(turf_col(p.xz, 0.6) * 1.6, colour, v_dark * 0.35 * colour, v_dark * mix(1.0, 0.55, colour));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = wave_glow(p) * (0.12 + ALBEDO);
	FOG = ink_haze(CAMERA_POSITION_WORLD, p);
	v_sun = far_sun(p);
	EMISSION += g_horizon * (1.0 - SHADOW) * ALBEDO;
}
INK_LIGHT
